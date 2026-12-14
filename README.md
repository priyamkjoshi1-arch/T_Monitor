Distribution Transformer Monitor

A single-file MATLAB simulation of a **100 kVA, 415 V (LV), ONAN distribution transformer** under four load scenarios. For each scenario it models per-phase currents, phase unbalance, neutral current, top-oil and hot-spot temperatures, and insulation ageing. It then runs a persistence-and-hysteresis alert engine and prints a log of alert events with suggested actions. Everything is drawn on one dark-themed dashboard.

The thermal model is a **simplified adaptation of IEC 60076-7**. It is meant for demonstration, teaching and prototyping alert logic, not for standards-compliant loading assessment.

---

## Quick start

```matlab
>> monitor
```

**Requirements**

- MATLAB R2018b or later (uses `yline` with name-value options)
- No toolboxes needed
- Fully synthetic data, with no input files

**Outputs**

| Output | Description |
|---|---|
| Command window | Per-scenario summary line plus a time-stamped alert event log |
| `DT_all_cases.png` | 4×4 dashboard, saved at 200 dpi in the current folder |
| Figure window | Same dashboard (1600×900, dark theme) |

The random seed is fixed (`rng(42)`), so results are reproducible.

---

## What it simulates

### Time base
- 48 hours at 1-minute resolution.
- **Day 1 is warm-up only.** It lets the oil temperature and alert counters settle.
- **Day 2 is analysed and reported**, with time shown as hour of day, 0–24 h.

### Transformer and load
- Rated: 100 kVA, 415 V line-to-line, so about 139 A rated line current.
- Power factor: 0.9 (used for the neutral-current phasor sum).
- Load follows a 24-point per-unit daily profile (`base`), smoothed with `pchip`.
- Ambient temperature follows a daily profile (`amb`, about 23–36 °C).
- 1 % Gaussian noise is applied to each phase current. The **same noise is reused in every scenario**, so differences between cases come only from the load multipliers.

### Scenarios

Each scenario scales the shared daily profile per phase (R, Y, B):

| # | Name | R | Y | B | Intent |
|---|---|---|---|---|---|
| 1 | Balanced | 0.78 | 0.78 | 0.78 | Healthy baseline |
| 2 | Unbalanced | 1.15 | 0.85 | 0.65 | Same average load, uneven phases |
| 3 | Overload | 1.45 | 1.35 | 1.25 | Sustained over-rating |
| 4 | Rebalanced | 0.90 | 0.85 | 0.90 | Corrective action applied |

---

## Calculations

**Phase unbalance (%)**

```
unb = 100 · max(|I_phase − I_avg|) / I_avg
```

**Per-unit loading:** `K = I / I_rated`, and `Kmax` is the most heavily loaded phase.

**Neutral current:** magnitude of the phasor sum of the three phase currents, with 120° spacing and a fixed power-factor angle.

**Thermal model** (explicit 1-minute Euler steps)

| Quantity | Steady-state target | Time constant |
|---|---|---|
| Top-oil temperature `To` | `Ta + 55·((1 + 5·mean(K²))/6)^0.8` | 180 min |
| Hot-spot rise over oil `dH` | `23·Kmax^1.6` | 8 min |
| Hot spot `Th` | `To + dH` | |

The constants correspond to a 55 K rated top-oil rise, a loss ratio of 5, an oil exponent of 0.8, a 23 K hot-spot gradient and a winding exponent of 1.6. Total load drives the oil, while the **worst single phase** drives the winding gradient.

**Insulation ageing**

```
life = Σ 2^((Th − 98) / 6) / 60      [equivalent ageing hours over the 24 h day]
```

The ageing rate doubles every 6 °C above a 98 °C reference. A value of 24 h means the day aged the insulation at the nominal rate. Higher means accelerated ageing.

---

## Alert engine

Three quantities are monitored every minute:

| Quantity | Signal | Warning | Critical | Hysteresis |
|---|---|---|---|---|
| Loading | `100 · Kmax` (%) | > 80 | > 100 | 5 |
| Unbalance | `unb` (%), only evaluated when avg current > 20 % of rated | > 10 | > 20 | 2 |
| Top-oil temperature | `To` (°C) | > 90 | > 105 | 3 |

**Rules**

1. **Persistence:** a threshold must be exceeded for `hold_min = 15` consecutive minutes before the alert escalates. This filters out short spikes.
2. **Hysteresis:** an alert steps down only after the signal falls below its threshold minus the hysteresis band. This prevents chattering.
3. **Step-down:** Critical goes to Warning to OK, one level at a time.
4. The unbalance signal is gated at low load, because percentage unbalance is meaningless on a nearly unloaded transformer.

Alert states are `0 = OK`, `1 = Warn`, `2 = Crit`.

---

## Console output

For each scenario, a summary line is printed:

```
=== <Scenario> ===
Peak loading X%, top oil X C, hot spot X C, life used X h
```

This is followed by one line per alert **state change**:

```
at  HH:MM | <Quantity> | <SEVERITY> | <value><unit> | heaviest <R/Y/B> | <suggested action>
```

`active at` replaces `at` if the alert is already active at 00:00 of the analysed day.

**Suggested action logic**

| Condition | Action |
|---|---|
| Alert cleared or stepping down | `monitor` |
| Unbalance > 10 % at that moment | `shift load off phase <heaviest phase>` |
| Otherwise | `reduce load / plan upgrade` |

---

## Dashboard layout

Each column is one scenario, and each row is one signal group:

| Row | Content |
|---|---|
| 1 | Phase currents (R red, Y yellow, B blue), neutral (white dashed), rated current (purple dotted). Title shows peak loading. |
| 2 | Unbalance (%), with 10 % warning and 20 % critical lines |
| 3 | Hot spot (red), top oil (blue), ambient (dotted). Warning (90 °C) and critical (105 °C) lines are the top-oil thresholds. Title shows life used. |
| 4 | Alert state over time: loading (red), unbalance (orange), top oil (blue) |

---

## Customising

| To change | Edit |
|---|---|
| Transformer rating or voltage | `S_rated`, `V_LL` |
| Power factor | `pf` |
| Daily load shape or ambient profile | `base`, `amb` (25 values, hours 0–24) |
| Scenarios | `names`, `mult` (one row per case, columns R, Y, B) |
| Alert thresholds | `warnT`, `critT`, `hys`, `hold_min` |
| Thermal behaviour | `To_ss` and `Hs_ss` equations, plus the `180` and `8` time constants in the loop |
| Ageing reference | The `98` and `6` in the `life` line |
| Noise level | The `0.01` in `noise` |

**Notes**

- The dashboard grid is hard-coded to **four scenarios** (`subplot(4,4,…)`). If you add or remove a scenario, update the grid size and the `4+s`, `8+s`, `12+s` indices.
- To use **measured data**, replace the synthetic `I` (N×3 matrix of R/Y/B currents in amps), `Ta` and `t` with logged values at 1-minute resolution, and keep the warm-up convention or adjust `day`.

---

## Limitations

- Simplified, not IEC 60076-7 compliant. It omits oil viscosity effects, a separate winding time constant model with proper coupling, tap changer position, and harmonic losses.
- Load, ambient temperature and noise are synthetic.
- Neutral current assumes the same power-factor angle on all phases.
- Euler integration with a 1-minute step is adequate for these time constants but is not a general-purpose solver.
- Thresholds are illustrative. Set them according to your utility's policy and the transformer's nameplate before any real use.
