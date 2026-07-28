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
Captures the two onboard microphones of an Olimex ESP32-ADF.

The program prints peak, average absolute, and DC levels for each channel
every 250 ms. The codec DAC remains powered down and muted.

Rev.C controls the speaker amplifier from the headphone-detect net rather
than a GPIO. The 48 kHz sample rate keeps LRCLK above the audible range even
when speakers are connected.
*/

MCLK ::= 0
SCLK ::= 5
LRCK ::= 25
ASDOUT ::= 35

SCL ::= 23
SDA ::= 18

SAMPLE-RATE ::= 48_000
DECIMATION ::= 3
METER-FRAMES ::= SAMPLE-RATE / DECIMATION / 4

level-db_ peak/int -> float:
  if peak == 0: return -96.0
  return 20.0 * (math.log (peak / 32768.0) 10)

run-meter_ input/i2s.Bus -> none:
  buffer := ByteArray 1024
  frames := 0
  left-sum := 0
  right-sum := 0
  left-absolute-sum := 0
  right-absolute-sum := 0
  left-peak := 0
  right-peak := 0

  while true:
    count := input.read buffer
    if count == null: continue

    offset := 0
    while offset + 3 < count:
      left := LITTLE-ENDIAN.int16 buffer offset
      right := LITTLE-ENDIAN.int16 buffer offset + 2
      left-absolute := left.abs
      right-absolute := right.abs

      left-sum += left
      right-sum += right
      left-absolute-sum += left-absolute
      right-absolute-sum += right-absolute
      if left-absolute > left-peak: left-peak = left-absolute
      if right-absolute > right-peak: right-peak = right-absolute

      frames++
      offset += 4 * DECIMATION

    if frames < METER-FRAMES: continue

    print "mic: L $(%.1f level-db_ left-peak) dBFS avg=$(left-absolute-sum / frames) dc=$(left-sum / frames) | R $(%.1f level-db_ right-peak) dBFS avg=$(right-absolute-sum / frames) dc=$(right-sum / frames) | overruns=$(input.errors --overrun)"

    frames = 0
    left-sum = 0
    right-sum = 0
    left-absolute-sum = 0
    right-absolute-sum = 0
    left-peak = 0
    right-peak = 0

main:
  i2c-bus := i2c.Bus
      --scl=gpio.Pin SCL
      --sda=gpio.Pin SDA
      --frequency=100_000
  i2c-device := i2c-bus.device es8388.Es8388.I2C-ADDRESS

  channel := i2s.Bus
      --master
      --mclk=gpio.Pin MCLK
      --rx=gpio.Pin ASDOUT
      --ws=gpio.Pin LRCK
      --sck=gpio.Pin SCLK

  codec := es8388.Es8388 i2c-device channel
      --bits-per-sample=16
      --sample-rate=SAMPLE-RATE
      --slots=i2s.Bus.SLOTS-STEREO-BOTH
      --start
      --capture
      --no-playback
      --adc-input=es8388.Es8388.ADC-INPUT-1
      --mic-gain=24
      --adc-gain=0

  print "Capturing both onboard microphones at $SAMPLE-RATE Hz."
  try:
    run-meter_ channel
  finally:
    codec.close
    channel.stop
