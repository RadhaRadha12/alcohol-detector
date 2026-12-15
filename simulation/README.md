# Alcohol detector simulation (MATLAB)

> **Added in December 2026.** This is a simulation write-up of an Arduino + MQ-3 alcohol detector. The original project files were not kept; nothing here is a copy of them, and the numbers are not measured data.

`alcohol_detector_sim.m` simulates the sensor and the alarm logic:

- **MQ-3 sensor:** resistance falls with alcohol concentration (power-law fit to the datasheet curve), read through a 200 kΩ load resistor as a voltage on the Arduino's 10-bit ADC. Includes the sensor's slow response (≈4 s rise, ≈25 s recovery), a heater warm-up period after power-on, and noise.
- **Breath tests:** a sober person, a person clearly over the limit, and a person just over the limit blowing weakly.
- **Arduino logic:** ignore readings for 2 minutes while the heater warms up; raise the alarm when the reading stays above the threshold for 1 s; latch the buzzer and cut a relay (for example an ignition lock) until reset.
- **Limit:** India's drink-driving limit of 30 mg per 100 mL of blood (0.03 % BAC), about 0.14 mg/L in breath.

## Run it

```matlab
alcohol_detector_sim
```

Plain MATLAB, no toolboxes needed. Tested on MATLAB R2025b. Plots are saved to `results/`.

## Results

| Test | Peak ADC | Result |
|---|---|---|
| Sober | ~50 | no alarm |
| 0.40 mg/L (well over the limit) | ~770 | **alarm** |
| 0.16 mg/L, weak blow | ~550 | missed |

- The threshold (612 counts) is set so a strong 5 s blow at the legal limit just trips it.
- The sensor is slow: in a 5 s blow it reaches only part of its final reading, so how hard and how close the person blows matters. A weak blow is only caught above about 0.24 mg/L.
- Right after power-on the cold sensor reads high. The 2-minute warm-up lockout stops this from causing false alarms.

![Test sequence](results/alcohol_test_sequence.png)

![Sensitivity](results/alcohol_sensitivity.png)
