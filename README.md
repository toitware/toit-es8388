# ES8388
Driver for the ES8388 audio codec.

## References
- [datasheet](https://www.lcsc.com/datasheet/lcsc_datasheet_1912111437_Everest-semi-Everest-Semiconductor-ES8388_C365736.pdf)
- [user guide](https://dl.radxa.com/rock2/docs/hw/ds/ES8388%20user%20Guide.pdf)
- [ESP-ADF driver](https://github.com/espressif/esp-adf/tree/60054d26e02b358de2ac3db0d2b631a46ae240b8/components/audio_hal/driver/es8388)

The driver supports I²S playback by default. Pass `--capture` to the
constructor to enable ADC capture, and `--no-playback` for capture-only use.
The examples include playback and stereo microphone bring-up for the Olimex
ESP32-ADF.

Call `codec.close` before stopping the I²S bus. This mutes and powers down the
codec while its clocks are still available; the caller remains responsible
for stopping and closing the bus and serial device.

On the Olimex ESP32-ADF Rev.C, `codec.close` does not disable the separate
PAM8003 speaker amplifier. Its active-low shutdown input is controlled by the
headphone-detect circuit and solder jumper SJ1, not by an ESP32 GPIO. Insert a
headphone plug, close SJ1, or add external shutdown control if the amplifier
must be silent while the codec is off.


## Features and bugs
Please file feature requests and bugs at the [issue tracker][tracker].

[tracker]: https://github.com/toitware/toit-es8388/issues
