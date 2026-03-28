# Precision Nutrition Decision Tool for Meat-Type Chickens

An R Shiny decision support tool for dynamic diet optimisation in broiler and dual-purpose (Noiler) chickens under Nigerian tropical production conditions.

> This tool is being developed as part of an ongoing PhD project at the University of Ibadan, Nigeria. The current version is a working prototype. Model parameters will be updated progressively as experimental data from Studies 2, 3, and 4 are generated.

---

## What This Tool Does

Nigerian poultry producers use fixed feed formulations designed for temperate-climate fast-growing broilers. These formulations do not account for:

- Strain differences between fast-growing broilers and dual-purpose Noiler birds
- Tropical ambient temperatures that shift energy partitioning toward thermoregulation
- Different target market weights (1.5 kg, 2.0 kg, 2.5 kg) that require different feeding strategies
- Local ingredient costs and availability

This tool allows a producer or nutritionist to input their specific conditions and receive a tailored feeding programme with predicted nutrient requirements, expected growth performance, and estimated feed cost.

---

## Inputs

| Input | Options |
|-------|---------|
| Genetic strain | Fast-growing broiler / Dual-purpose Noiler |
| Target market weight | 1.5 kg / 2.0 kg / 2.5 kg |
| Production phase | Starter / Grower / Finisher |
| Ambient temperature | Thermoneutral (21-25°C) / Mild heat (26-30°C) / Heat stress (>30°C) |
| Feed ingredient prices | Maize, Soybean meal, Fish meal (NGN/kg) |
| Available ingredients | Maize, Sorghum, Cassava, Wheat offal, Soybean meal, Groundnut cake, Fish meal |

---

## Outputs

| Output | Description |
|--------|-------------|
| Predicted MEI | Metabolisable Energy Intake (kcal/bird/day) |
| Predicted HP | Heat Production (kcal/bird/day) |
| Predicted RE | Retained Energy for growth (kcal/bird/day) |
| Recommended ME density | kcal ME/kg feed |
| Recommended Lysine | % of diet |
| Recommended Lys:Met ratio | Target 3.0:1 to 3.5:1 |
| Recommended Lys:Thr ratio | Target 1.3:1 to 1.5:1 |
| Predicted days to market weight | Days from day 1 |
| Estimated feed cost per kg gain | NGN/kg |
| Estimated nitrogen excretion | g N/bird/cycle |

---

## The Model Behind the Tool

### Growth: Gompertz Function

```
BW(t) = A × exp(-exp(-B × (t - t*)))
```

Where:
- BW(t) = body weight at age t (g)
- A = asymptotic mature weight (g)
- B = rate of maturing (per day)
- t* = age at maximum growth rate (days)

Strain-specific parameters (preliminary, from literature):

| Parameter | Fast-growing Broiler | Dual-purpose Noiler |
|-----------|---------------------|---------------------|
| A (g) | 4,200 | 2,800 |
| B (per day) | 0.045 | 0.032 |
| t* (days) | 21 | 38 |

### Energy Partitioning

```
MEI = HP + RE
HP  = a × BW^b + c × ADWG^d
RE  = REF + REP
REF = Carcass fat (g) × 9.13 kcal/g
REP = Carcass protein (g) × 5.64 kcal/g
```

Model parameters (van der Klein et al., 2020; re-fitted from MSc data):
- a = 93.9781, b = 0.6438, c = 23.3313, d = 1.6229

Strain adjustment factors (Tallentire et al., 2016):
- Noiler maintenance: +12% relative to fast-growing broiler
- Noiler protein deposition: -23% relative to fast-growing broiler
- Noiler lipid accretion: +18% relative to fast-growing broiler

### Amino Acid Requirements

Lysine requirement is estimated as a function of protein deposition rate:

```
Lys_req (g/day) = REP / (protein_energy_value × lys_in_body_protein)
```

Lysine:Methionine and Lysine:Threonine ratios are adjusted by:
- Strain (Noiler requires higher ratios)
- Ambient temperature (heat stress increases relative AA requirements)

---

## Repository Structure

```
precision-nutrition-decision-tool/
├── app.R                    # Main Shiny app (UI + Server)
├── R/
│   ├── gompertz.R           # Growth curve functions
│   ├── energy_partition.R   # Energy partitioning model
│   ├── aa_requirements.R    # Amino acid requirement functions
│   └── feed_cost.R          # Feed cost and optimisation
├── data/
│   ├── strain_params.csv    # Gompertz parameters by strain
│   ├── ingredient_costs.csv # Default ingredient prices (NGN/kg)
│   └── aa_profiles.csv      # Amino acid profiles of ingredients
├── tests/
│   └── test_models.R        # Unit tests for model functions
└── README.md
```

---

## Current Development Status

| Component | Status |
|-----------|--------|
| UI layout and inputs | Done |
| Gompertz growth prediction | Done (literature parameters) |
| Energy partitioning model | Done (MSc-fitted parameters) |
| Amino acid requirement module | In progress |
| Feed cost optimisation | In progress |
| Experimental parameter validation | Pending (Studies 2 and 3, 2026-2027) |
| Field validation with farm survey data | Pending (Study 1, 2026) |

---

## How to Run

**Install R dependencies:**

```r
install.packages(c("shiny", "shinydashboard", "ggplot2", "dplyr", "DT"))
```

**Launch the app:**

```r
shiny::runApp("app.R")
```

Or run directly from GitHub:

```r
shiny::runGitHub("precision-nutrition-decision-tool", "ShinaOwolabi")
```

---

## PhD Research Context

This tool is the applied output of:

> Owolabi, S. J. (2026-ongoing). *Dynamic Formulation Models for Precision Nutrition in Meat-Type Chickens.* PhD Thesis, University of Ibadan, Nigeria. Supervisor: Dr. Oluwafunmilayo O. Adeleye.

The PhD comprises four studies:

1. Meta-analysis and farm survey (Oyo and Ogun States, 15-20 farms)
2. Strain-specific energy partitioning experiment (broiler vs Noiler, 2×3 factorial)
3. Market weight optimisation experiment (1.5 kg, 2.0 kg, 2.5 kg targets)
4. Dynamic model development, validation, and this decision support tool

Model parameters will be updated in this repository as experimental data become available.

---

## References

- van der Klein, S. A. S., et al. (2020). Mathematical modeling of energy partitioning in broilers. *Poultry Science.*
- Tallentire, C. W., et al. (2016). Breeding for efficiency in the broiler chicken. *Agronomy for Sustainable Development, 36*(4), 66.
- Sakomura, N. K., et al. (2019). Modeling amino acid requirements of poultry. *Animal Frontiers, 9*(4), 20-28.
- Larbier, M., & Leclercq, B. (1992). *Nutrition and Feeding of Poultry.* Nottingham University Press.

---

## Author

**Shina James Owolabi, RAS**
PhD Candidate, Animal Science, University of Ibadan
Registered Animal Scientist | NIAS/RAS/02923

- ORCID: [0009-0005-2849-1045](https://orcid.org/0009-0005-2849-1045)
- LinkedIn: [shinajamesowolabi](https://www.linkedin.com/in/shinajamesowolabi)
- SciProfiles: [shinajamesowolabi](https://sciprofiles.com/profile/shinajamesowolabi)

---

## License

Shared for academic and educational purposes. Cite the PhD thesis if you adapt this work. Commercial use requires written permission from the author.
