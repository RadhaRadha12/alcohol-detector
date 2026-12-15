# Alcohol detector simulation (MATLAB)

> **Added in December 2026.** This is a simulation write-up of an Arduino + MQ-3 alcohol detector. The original project files were not kept; nothing here is a copy of them, and the numbers are not measured data.

`alcohol_detector_sim.m` simulates the sensor and the alarm logic:

- **MQ-3 sensor:** resistance falls with alcohol concentration (power-law fit to the datasheet curve), read through a 200 kΩ load resistor as a voltage on the Arduino's 10-bit ADC. Includes the sensor's slow response (≈4 s rise, ≈25 s recovery), a heater warm-up period after power-on, and noise.
- **Breath tests:** a sober person, a person clearly over the limit, and a person just over the limit blowing weakly.
- **Arduino logic:** ignore readings for 2 minutes while the heater warms up; raise the alarm when the reading stays above the threshold for 1 s; latch the buzzer and cut a relay (for example an ignition lock) until reset.
- **Limit:** India's drink-driving limit of 30 mg per 100 mL of blood (0.03 % BAC), about 0.14 mg/L in breath.

## Hardware → simulation parameters

No schematic or code from the original build survives. The circuit is the standard one from the MQ-3 datasheet.

| Part | Value | Simulation parameter | Source |
|---|---|---|---|
| MQ-3 sensor | R0 = 1–8 MΩ at 0.4 mg/L (2 MΩ used), slope −0.67, clean air ~60×R0 | `mq.R0`, `mq.b`, `mq.clean` | datasheet |
| Load resistor RL | 200 kΩ (datasheet allows 100–470 kΩ) | `RL` | datasheet |
| Supply / heater | 5 V | `Vc` | datasheet |
| Arduino ADC | 10-bit, 5 V | `adcN` | Arduino Uno/Nano |
| Response and recovery times | ~4 s / ~25 s | `mq.tauUp`, `mq.tauDn` | assumed |
| Buzzer + relay | latched alarm until reset | `latched` | design choice |

## Design changes suggested by the simulation

These are recommendations from the simulation, not tested on hardware.

1. **Calibrate every unit** with a known alcohol sample and store its own threshold. With the datasheet's 1–8 MΩ spread, one fixed threshold either false-alarms or misses.
2. **Use the top of the datasheet's load-resistor range (470 kΩ)** to roughly double the signal at the limit, from ~35 to ~75 ADC counts.
3. **Ask for a longer blow (≥ 10 s) or detect breath flow**, because the sensor needs time to respond and a weak 5 s blow is missed.
4. **Keep the warm-up lockout** (≥ 2 min): a cold sensor reads high right after power-on.

## Run it

```matlab
alcohol_detector_sim
```

Plain MATLAB, no toolboxes needed. Tested on MATLAB R2025b. Plots are saved to `results/`.

## Results

| Test | Peak ADC | Result |
|---|---|---|
| Sober | ~4 | no alarm |
| 0.40 mg/L (well over the limit) | ~65 | **alarm** |
| 0.16 mg/L, weak blow | ~28 | missed |

- With the datasheet's 200 kΩ load resistor and a typical 2 MΩ sensor, the signal is small: the legal limit gives only about 35 ADC counts (~0.17 V). The threshold (31 counts) is set so a strong 5 s blow at the limit just trips it.
- The sensor is slow: in a 5 s blow it reaches only part of its final reading, so how hard and how close the person blows matters. A weak blow is only caught above about 0.23 mg/L.
- Right after power-on the cold sensor reads high. The 2-minute warm-up lockout stops this from causing false alarms.
- **Calibration matters most.** The datasheet allows R0 anywhere from 1 to 8 MΩ. With the same threshold, a 1 MΩ sensor alarms at 0.05 mg/L (false alarms), a 4 MΩ sensor only at 0.36 mg/L, and an 8 MΩ sensor never in this range. Each unit must be calibrated with a known alcohol sample.

![Test sequence](results/alcohol_test_sequence.png)

![Sensitivity](results/alcohol_sensitivity.png)

## Model and equations

- **Sensitivity curve:** `Rs/R0 = A·C^b` with `b = −0.67` and `A = 0.4^0.67`, so `Rs = R0` at 0.4 mg/L, which is how the datasheet defines R0. This gives `Rs(1 mg/L)/Rs(0.4 mg/L) = 0.54`, within the datasheet's limit of ≤ 0.6. Clean air is capped at `Rs/R0 = 60`.
- **Circuit:** `Vout = Vc·RL/(Rs + RL)` with Vc = 5 V and RL = 200 kΩ (datasheet), read as `ADC = 1023·Vout/5`.
- **Dynamics:** the gas reaching the sensor follows a first-order lag, ~4 s on the way up and ~25 s on the way down. A cold heater makes Rs read low for the first ~30 s.
- **Breath to blood:** BAC (%) ≈ 0.21 × breath alcohol (mg/L), from the 2100:1 blood-to-breath ratio.

## Limitations

- No temperature or humidity effect (the datasheet shows Rs changing by about ±15 % across normal conditions).
- The MQ-3 also reacts to other gases (benzine, hexane, LPG, CO), so it is a screening sensor, not a breathalyser.
- The heater draws up to 750 mW, which matters if the device runs from a battery.
- Datasheet: [Hanwei MQ-3](https://cdn.sparkfun.com/assets/6/a/1/7/b/MQ-3.pdf)
