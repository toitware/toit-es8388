// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by a Zero-Clause BSD license that can
// be found in the examples/LICENSE file.

import gpio
import i2c
import i2s
import io show LITTLE-ENDIAN
import math

import es8388

/**
Plays a gentle test tone through the Olimex ESP32-ADF speaker connectors.

The codec stays muted until I2S is running. The 440 Hz tone fades in for four
seconds, holds for one second, and fades out for two seconds.
*/

MCLK ::= 0
SCLK ::= 5
LRCK ::= 25
DSDIN ::= 26

SCL ::= 23
SDA ::= 18

SAMPLE-RATE ::= 48_000
WAVE-TABLE-FRAMES ::= 1_200
WAVE-TABLE-CYCLES ::= 11
TONE-FREQUENCY ::= SAMPLE-RATE * WAVE-TABLE-CYCLES / WAVE-TABLE-FRAMES
MAXIMUM-SAMPLE ::= 16_384
RAMP-LEVELS ::= 6
ATTACK-REPETITIONS ::= 27
HOLD-REPETITIONS ::= 40
RELEASE-REPETITIONS ::= 13

make-wave-table_ level/int -> ByteArray:
  result := ByteArray WAVE-TABLE-FRAMES * 4
  maximum := MAXIMUM-SAMPLE * level / (RAMP-LEVELS - 1)
  WAVE-TABLE-FRAMES.repeat: |frame/int|
    angle := 2.0 * math.PI * WAVE-TABLE-CYCLES * frame / WAVE-TABLE-FRAMES
    sample := ((math.sin angle) * maximum).to-int
    offset := frame * 4
    LITTLE-ENDIAN.put-int16 result offset sample
    LITTLE-ENDIAN.put-int16 result offset + 2 sample
  return result

play_ channel/i2s.Bus data/ByteArray repetitions/int -> none:
  repetitions.repeat:
    channel.write data

main:
  // Each table contains an integral number of cycles, so changing level at a
  // table boundary cannot introduce a waveform discontinuity.
  wave-tables := List RAMP-LEVELS: |level/int|
    make-wave-table_ level

  i2c-bus := i2c.Bus
      --scl=gpio.Pin SCL
      --sda=gpio.Pin SDA
      --frequency=100_000
  i2c-device := i2c-bus.device es8388.Es8388.I2C-ADDRESS

  channel := i2s.Bus
      --master
      --mclk=gpio.Pin MCLK
      --tx=gpio.Pin DSDIN
      --ws=gpio.Pin LRCK
      --sck=gpio.Pin SCLK

  codec := es8388.Es8388 i2c-device channel
      --bits-per-sample=16
      --sample-rate=SAMPLE-RATE
      --slots=i2s.Bus.SLOTS-STEREO-BOTH
      --no-start
      --muted
      --gain=-120
      --volume=-90
  // The board's PAM8003 speaker amplifier uses LOUT2 and ROUT2.
  codec.set-out-volume --output=2 -90

  print "Starting a very soft $TONE-FREQUENCY Hz tone; volume will rise gradually."
  silence/ByteArray := wave-tables[0]
  preloaded := channel.preload silence
  while preloaded != 0:
    preloaded = channel.preload silence
  codec.set-mute false
  channel.start

  try:
    RAMP-LEVELS.repeat: |level/int|
      play_ channel wave-tables[level] ATTACK-REPETITIONS
    play_ channel wave-tables[RAMP-LEVELS - 1] HOLD-REPETITIONS
    RAMP-LEVELS.repeat: |step/int|
      level := RAMP-LEVELS - 1 - step
      play_ channel wave-tables[level] RELEASE-REPETITIONS
  finally:
    // Rev.C keeps its separate PAM8003 speaker amplifier enabled after this
    // shuts down the codec. The headphone-detect circuit or SJ1 disables it.
    codec.close
    channel.stop

  print "Speaker test complete; I2S underruns: $(channel.errors --underrun)."
