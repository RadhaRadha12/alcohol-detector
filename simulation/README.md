# Alcohol detector simulation (MATLAB)

> **Added in December 2026.** This is a simulation write-up of an Arduino + MQ-3 alcohol detector. The original project files were not kept; nothing here is a copy of them, and the numbers are not measured data.

There are two versions of the same model, and they give the same results:

- `alcohol_detector_sim.m`: a plain MATLAB script.
- `simulink/alcohol_model.slx`: a **Simulink model** with one block per part of the circuit (see [Simulink model](#simulink-model) below).

Both use the same values (`alcohol_params.m`) and the same alarm logic (`alcohol_logic.m`). They simulate the sensor and the alarm logic:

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
| Buzzer + relay | latched alarm until reset | `alcohol_logic.m` | design choice (no original sketch) |

## Design changes suggested by the simulation

These are recommendations from the simulation, not tested on hardware.

1. **Calibrate every unit** with a known alcohol sample and store its own threshold. With the datasheet's 1–8 MΩ spread, one fixed threshold either false-alarms or misses.
2. **Use the top of the datasheet's load-resistor range (470 kΩ)** to roughly double the signal at the limit, from ~35 to ~75 ADC counts.
3. **Ask for a longer blow (≥ 10 s) or detect breath flow**, because the sensor needs time to respond and a weak 5 s blow is missed.
4. **Keep the warm-up lockout** (≥ 2 min): a cold sensor reads high right after power-on. A brand-new sensor also needs the datasheet's **first preheat of over 24 hours** before its readings settle, so burn it in before calibrating.
5. **Check the load resistor on the MQ-3 module.** The sim uses the datasheet's 200 kΩ. If a ready-made module is used, read the code on its load resistor: with 1 kΩ (marked `102`), the reading at the limit is 0 ADC counts instead of about 42, because the sensor's resistance is in the megohms. Replace it with 200–470 kΩ.
6. **Use the Arduino's 1.1 V internal reference** (`analogReference(INTERNAL)` on an Uno or Nano). The signal never goes above about 0.4 V in these tests, so this gives about 4.5× finer steps (the limit becomes about 150 counts instead of 35). Do it only once the load resistor is fixed, and keep the warm-up lockout: readings above 1.1 V simply show as 1023, which is fine for an alarm.

## Run it

```matlab
alcohol_detector_sim         % script version, plain MATLAB
cd simulink
build_alcohol_model          % builds and saves alcohol_model.slx (already in the repo)
run_alcohol_model            % runs the Simulink model and saves its plots
```

The script needs plain MATLAB only; the Simulink model needs Simulink. Tested on MATLAB R2025b. Plots are saved to `results/` and `simulink/results/`.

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

## Simulink model

![Simulink model](simulink/results/alcohol_simulink_model.png)

| Block | What it is in the circuit |
|---|---|
| Breath tests | the three 5 s blows: sober, over the limit, weak blow just over |
| Gas reaching sensing layer (MATLAB Function) + `Ce` integrator | the alcohol reaching the MQ-3's sensing layer: fast rise, slow recovery |
| MQ-3 sensing layer Rs | sensor resistance from the datasheet curve, with heater warm-up drift |
| RL divider (AOUT) | the load resistor: `Vout = Vc·RL/(Rs + RL)` |
| ADC counts per volt, ADC noise, 10-bit ADC, 0-1023 range, analogRead A0 | the Arduino's analog input, read every 100 ms |
| millis(), Reset button | the Arduino's clock and the reset push-button |
| Arduino alarm logic | warm-up lockout, 1 s above threshold, latch until reset (code in `alcohol_logic.m`) |
| Buzzer + relay | the outputs |

Results from the Simulink model match the script: sober peak 6 counts (no alarm), 0.40 mg/L peak 66 counts (alarm), weak blow at 0.16 mg/L peak 27 counts (missed); the alarm stays latched until the reset at 7 minutes. The small differences come from the different random noise.

![Simulink results](simulink/results/alcohol_simulink_results.png)

## Model and equations

- **Sensitivity curve:** `Rs/R0 = A·C^b` with `b = −0.67` and `A = 0.4^0.67`, so `Rs = R0` at 0.4 mg/L, which is how the datasheet defines R0. This gives `Rs(1 mg/L)/Rs(0.4 mg/L) = 0.54`, within the datasheet's limit of ≤ 0.6. Clean air is capped at `Rs/R0 = 60`.
- **Circuit:** `Vout = Vc·RL/(Rs + RL)` with Vc = 5 V and RL = 200 kΩ (datasheet), read as `ADC = 1023·Vout/5`.
- **Dynamics:** the gas reaching the sensor follows a first-order lag, ~4 s on the way up and ~25 s on the way down. A cold heater makes Rs read low for the first ~30 s.
- **Breath to blood:** BAC (%) ≈ 0.21 × breath alcohol (mg/L), from the 2100:1 blood-to-breath ratio.

## Limitations

- No temperature or humidity effect (the datasheet shows Rs changing by about ±15 % across normal conditions).
- The MQ-3 also reacts to other gases (benzine, hexane, LPG, CO), so it is a screening sensor, not a breathalyser.
- The heater draws up to 750 mW, which matters if the device runs from a battery.
- The 2-minute warm-up models daily power-on only. The datasheet's 24-hour first preheat of a new sensor is not modelled.
- The breath-to-sensor dilution (80 % strong blow, 45 % weak blow) is an assumption; a real breathalyser controls it with a mouthpiece and a minimum blow volume.
- Datasheet: [Hanwei MQ-3](https://cdn.sparkfun.com/assets/6/a/1/7/b/MQ-3.pdf)
