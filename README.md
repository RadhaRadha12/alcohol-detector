# Alcohol Detector (MQ-3) — simulation

> **Simulation only, added in December 2026.** An Arduino + MQ-3 alcohol detector, written up as a MATLAB simulation and a Simulink model. The original hardware project's files were not kept, so nothing here is a copy of them and the numbers are not measured data.

An MQ-3 gas sensor's resistance falls when it smells alcohol. Read through a load resistor on the Arduino's analog pin, that becomes a voltage. When the reading stays above a threshold, the Arduino sounds a buzzer and can cut a relay, for example an ignition lock, until it is reset.

## What the simulation covers

- MQ-3 sensitivity curve (power-law fit to the datasheet), slow rise and recovery, heater warm-up after power-on, noise
- 10-bit Arduino ADC through a 200 kΩ load resistor
- Alarm logic: 2-minute warm-up lockout, 1 s above threshold to trigger, latched alarm and relay until reset
- Breath tests against India's drink-driving limit (0.03 % BAC, about 0.14 mg/L in breath)

![Simulink model](simulation/simulink/results/alcohol_simulink_model.png)

![Test sequence](simulation/results/alcohol_test_sequence.png)

Key findings: the sensor is slow, so a 5 s blow only reaches part of its final reading, and a weak blow is caught only above about 0.23 mg/L. The sensor's resistance also varies up to 8× between units (datasheet: 1–8 MΩ), so each detector has to be calibrated or the same threshold gives false alarms on one unit and misses on another. The load resistor also matters: the datasheet's 200 kΩ gives a small but usable signal, while a 1 kΩ resistor would give none.

Details, results and how to run it: [`simulation/`](simulation/README.md)
