# ============================================================
# Precision Nutrition Decision Tool for Meat-Type Chickens
# Author: Shina James Owolabi, RAS
# PhD Project: University of Ibadan, Nigeria
# Supervisor: Dr. Oluwafunmilayo O. Adeleye
# Version: 0.1 (Prototype — parameters from literature)
# ============================================================

library(shiny)
library(shinydashboard)
library(ggplot2)
library(dplyr)
library(DT)

# ---- MODEL FUNCTIONS ----------------------------------------

# Gompertz growth function
gompertz_bw <- function(t, A, B, t_star) {
  A * exp(-exp(-B * (t - t_star)))
}

# Average daily weight gain (g/day) — numerical derivative
gompertz_adwg <- function(t, A, B, t_star) {
  A * B * exp(-B * (t - t_star)) * exp(-exp(-B * (t - t_star)))
}

# Heat production model (van der Klein et al., 2020; re-fitted)
heat_production <- function(BW_kg, ADWG_g, strain_factor = 1.0) {
  a <- 93.9781; b <- 0.6438; c <- 23.3313; d <- 1.6229
  HP <- (a * (BW_kg ^ b) + c * (ADWG_g ^ d)) * strain_factor
  return(HP)
}

# Energy partitioning
energy_partition <- function(BW_kg, ADWG_g, fat_prop, protein_prop, strain_factor) {
  HP  <- heat_production(BW_kg, ADWG_g, strain_factor)
  REF <- (ADWG_g * fat_prop) * 9.13
  REP <- (ADWG_g * protein_prop) * 5.64
  RE  <- REF + REP
  MEI <- HP + RE
  list(MEI = MEI, HP = HP, RE = RE, REF = REF, REP = REP)
}

# Lysine requirement (g/day)
lysine_req <- function(REP_kcal, temp_factor = 1.0) {
  lys_in_protein <- 0.072  # g Lys per g body protein (NRC, 1994)
  protein_energy  <- 5.64  # kcal/g
  lys_g <- (REP_kcal / protein_energy) * lys_in_protein * temp_factor
  return(lys_g)
}

# Days to reach target BW
days_to_target <- function(target_kg, A, B, t_star) {
  target_g <- target_kg * 1000
  if (target_g >= A) return(NA)
  t <- t_star - (1 / B) * log(-log(target_g / A))
  return(ceiling(t))
}

# Strain parameters
strain_params <- list(
  "Fast-growing Broiler" = list(A = 4200, B = 0.045, t_star = 21,
                                 maint_factor = 1.00,
                                 fat_prop = 0.18, protein_prop = 0.18),
  "Dual-purpose Noiler"  = list(A = 2800, B = 0.032, t_star = 38,
                                 maint_factor = 1.12,
                                 fat_prop = 0.21, protein_prop = 0.14)
)

# Temperature adjustment factors
temp_factors <- list(
  "Thermoneutral (21-25 C)" = list(maint = 1.00, lys = 1.00),
  "Mild heat stress (26-30 C)" = list(maint = 1.05, lys = 1.05),
  "Heat stress (>30 C)"       = list(maint = 1.12, lys = 1.10)
)

# Amino acid ratios by strain and temperature
aa_ratios <- function(strain, temp) {
  base_lys_met <- if (strain == "Fast-growing Broiler") 3.0 else 3.3
  base_lys_thr <- if (strain == "Fast-growing Broiler") 1.3 else 1.45
  t_adj <- if (grepl("30", temp)) 0.15 else if (grepl("26", temp)) 0.08 else 0
  list(lys_met = round(base_lys_met + t_adj, 2),
       lys_thr = round(base_lys_thr + t_adj * 0.5, 2))
}

# Feed cost per kg gain
feed_cost_per_kg <- function(days, MEI_kcal_day, ME_density_kcal_kg,
                              price_per_kg_feed) {
  daily_feed_g  <- (MEI_kcal_day / ME_density_kcal_kg) * 1000
  total_feed_kg <- (daily_feed_g * days) / 1000
  cost_per_kg_gain <- (total_feed_kg * price_per_kg_feed)
  list(daily_feed_g = round(daily_feed_g, 1),
       total_feed_kg = round(total_feed_kg, 2),
       cost = round(cost_per_kg_gain, 0))
}

# ---- UI -----------------------------------------------------

ui <- dashboardPage(
  skin = "blue",

  dashboardHeader(
    title = "Precision Nutrition Tool",
    titleWidth = 280
  ),

  dashboardSidebar(
    width = 280,
    sidebarMenu(
      menuItem("Feeding Programme", tabName = "prog", icon = icon("seedling")),
      menuItem("Growth Curve", tabName = "growth", icon = icon("chart-line")),
      menuItem("About", tabName = "about", icon = icon("info-circle"))
    ),
    hr(),
    h5("  Inputs", style = "color:#ccc; padding-left:15px;"),

    selectInput("strain", "Genetic Strain",
                choices = c("Fast-growing Broiler", "Dual-purpose Noiler")),

    selectInput("market_wt", "Target Market Weight",
                choices = c("1.5 kg", "2.0 kg", "2.5 kg")),

    selectInput("phase", "Production Phase",
                choices = c("Starter (d1-21)", "Grower (d22-35)", "Finisher (d36+)")),

    selectInput("temp", "Ambient Temperature",
                choices = c("Thermoneutral (21-25 C)",
                            "Mild heat stress (26-30 C)",
                            "Heat stress (>30 C)")),

    hr(),
    h5("  Feed Economics", style = "color:#ccc; padding-left:15px;"),

    numericInput("me_density", "Dietary ME Density (kcal/kg)",
                 value = 3000, min = 2600, max = 3300, step = 50),

    numericInput("feed_price", "Feed Price (NGN/kg)",
                 value = 450, min = 100, max = 2000, step = 10),

    br(),
    actionButton("run", "Generate Programme",
                 style = "margin-left:15px; background-color:#1a6b9a; color:white;")
  ),

  dashboardBody(
    tabItems(

      # Tab 1: Feeding Programme
      tabItem(tabName = "prog",
        fluidRow(
          valueBoxOutput("box_mei"),
          valueBoxOutput("box_hp"),
          valueBoxOutput("box_re")
        ),
        fluidRow(
          valueBoxOutput("box_days"),
          valueBoxOutput("box_lys"),
          valueBoxOutput("box_cost")
        ),
        fluidRow(
          box(title = "Nutrient Recommendations", width = 6,
              status = "primary", solidHeader = TRUE,
              DTOutput("aa_table")),
          box(title = "Energy Partitioning", width = 6,
              status = "primary", solidHeader = TRUE,
              plotOutput("energy_pie", height = "280px"))
        ),
        fluidRow(
          box(title = "Summary", width = 12,
              status = "info", solidHeader = FALSE,
              verbatimTextOutput("summary_text"))
        )
      ),

      # Tab 2: Growth Curve
      tabItem(tabName = "growth",
        fluidRow(
          box(title = "Predicted Growth Curve (Gompertz)", width = 8,
              status = "primary", solidHeader = TRUE,
              plotOutput("growth_plot", height = "400px")),
          box(title = "Growth Parameters", width = 4,
              status = "info", solidHeader = TRUE,
              DTOutput("param_table"))
        )
      ),

      # Tab 3: About
      tabItem(tabName = "about",
        fluidRow(
          box(width = 12, status = "primary",
            h3("Precision Nutrition Decision Tool"),
            p("This tool is developed as part of a PhD project at the University of Ibadan, Nigeria."),
            p(strong("Title:"), "Dynamic Formulation Models for Precision Nutrition in Meat-Type Chickens"),
            p(strong("Author:"), "Shina James Owolabi, RAS | NIAS/RAS/02923"),
            p(strong("Supervisor:"), "Dr. Oluwafunmilayo O. Adeleye"),
            hr(),
            h4("Model Basis"),
            p("Growth predictions use the Gompertz function with strain-specific parameters from literature.
               Energy partitioning uses the van der Klein et al. (2020) framework re-fitted with MSc experimental data.
               Parameters will be updated progressively as PhD experimental data from Studies 2 and 3 become available."),
            hr(),
            h4("References"),
            tags$ul(
              tags$li("van der Klein et al. (2020). Mathematical modeling of energy partitioning in broilers. Poultry Science."),
              tags$li("Tallentire et al. (2016). Breeding for efficiency in the broiler chicken. Agronomy for Sustainable Development."),
              tags$li("Sakomura et al. (2019). Modeling amino acid requirements of poultry. Animal Frontiers."),
              tags$li("Larbier & Leclercq (1992). Nutrition and Feeding of Poultry. Nottingham University Press.")
            ),
            hr(),
            p(em("Version 0.1 — Prototype. Not for commercial use without experimental validation."))
          )
        )
      )
    )
  )
)

# ---- SERVER -------------------------------------------------

server <- function(input, output, session) {

  results <- eventReactive(input$run, {

    sp   <- strain_params[[input$strain]]
    tf   <- temp_factors[[input$temp]]
    mwt  <- as.numeric(gsub(" kg", "", input$market_wt))

    # Phase midpoint age
    age_mid <- switch(input$phase,
      "Starter (d1-21)"  = 10,
      "Grower (d22-35)"  = 28,
      "Finisher (d36+)"  = 42
    )

    BW_g    <- gompertz_bw(age_mid, sp$A, sp$B, sp$t_star)
    BW_kg   <- BW_g / 1000
    ADWG_g  <- gompertz_adwg(age_mid, sp$A, sp$B, sp$t_star)

    strain_maint <- sp$maint_factor * tf$maint
    ep <- energy_partition(BW_kg, ADWG_g,
                           sp$fat_prop, sp$protein_prop,
                           strain_maint)

    lys_g_day <- lysine_req(ep$REP, tf$lys)
    lys_pct   <- round((lys_g_day / ((ep$MEI / input$me_density) * 1000)) * 100, 2)

    aa <- aa_ratios(input$strain, input$temp)
    met_pct <- round(lys_pct / aa$lys_met, 2)
    thr_pct <- round(lys_pct / aa$lys_thr, 2)

    d_target <- days_to_target(mwt, sp$A, sp$B, sp$t_star)

    fc <- feed_cost_per_kg(d_target, ep$MEI, input$me_density, input$feed_price)

    n_excretion <- round(((ep$MEI / input$me_density * 1000) * 0.016 *
                           (1 - 0.65)) * d_target / 1000, 2)

    list(ep = ep, lys_pct = lys_pct, met_pct = met_pct, thr_pct = thr_pct,
         aa = aa, BW_kg = BW_kg, ADWG_g = ADWG_g,
         d_target = d_target, fc = fc, n_excretion = n_excretion,
         sp = sp, age_mid = age_mid)
  })

  output$box_mei <- renderValueBox({
    req(results())
    valueBox(paste0(round(results()$ep$MEI, 1), " kcal"),
             "ME Intake / bird / day", icon = icon("bolt"), color = "blue")
  })

  output$box_hp <- renderValueBox({
    req(results())
    valueBox(paste0(round(results()$ep$HP, 1), " kcal"),
             "Heat Production / bird / day", icon = icon("temperature-high"), color = "red")
  })

  output$box_re <- renderValueBox({
    req(results())
    valueBox(paste0(round(results()$ep$RE, 1), " kcal"),
             "Retained Energy / bird / day", icon = icon("leaf"), color = "green")
  })

  output$box_days <- renderValueBox({
    req(results())
    valueBox(paste0(results()$d_target, " days"),
             paste0("Days to ", input$market_wt), icon = icon("calendar"), color = "yellow")
  })

  output$box_lys <- renderValueBox({
    req(results())
    valueBox(paste0(results()$lys_pct, "%"),
             "Dietary Lysine", icon = icon("flask"), color = "purple")
  })

  output$box_cost <- renderValueBox({
    req(results())
    valueBox(paste0("N", format(results()$fc$cost, big.mark = ",")),
             "Est. Feed Cost (total)", icon = icon("coins"), color = "olive")
  })

  output$aa_table <- renderDT({
    req(results())
    r <- results()
    df <- data.frame(
      Nutrient = c("ME Density", "Crude Protein*", "Lysine",
                   "Methionine", "Threonine",
                   "Lys:Met Ratio", "Lys:Thr Ratio",
                   "Daily Feed (g)", "N Excretion (kg/cycle)"),
      Recommendation = c(
        paste0(input$me_density, " kcal/kg"),
        paste0(round(r$lys_pct / 0.072 * 0.01 * 100, 1), "%"),
        paste0(r$lys_pct, "%"),
        paste0(r$met_pct, "%"),
        paste0(r$thr_pct, "%"),
        paste0(r$aa$lys_met, ":1"),
        paste0(r$aa$lys_thr, ":1"),
        paste0(r$fc$daily_feed_g, " g"),
        paste0(r$n_excretion, " kg")
      )
    )
    datatable(df, options = list(dom = 't', paging = FALSE),
              rownames = FALSE, class = "compact stripe")
  })

  output$energy_pie <- renderPlot({
    req(results())
    ep <- results()$ep
    df <- data.frame(
      Fraction = c("Heat Production", "Fat Retention (REF)", "Protein Retention (REP)"),
      Value    = c(ep$HP, ep$REF, ep$REP)
    )
    ggplot(df, aes(x = "", y = Value, fill = Fraction)) +
      geom_bar(stat = "identity", width = 1, color = "white") +
      coord_polar("y") +
      scale_fill_manual(values = c("#E84855", "#2E86AB", "#F18F01")) +
      theme_void() +
      theme(legend.position = "bottom", legend.title = element_blank(),
            legend.text = element_text(size = 10))
  })

  output$summary_text <- renderPrint({
    req(results())
    r <- results()
    cat("Strain:              ", input$strain, "\n")
    cat("Target market weight:", input$market_wt, "\n")
    cat("Production phase:    ", input$phase, "\n")
    cat("Temperature:         ", input$temp, "\n")
    cat("--------------------------------------------\n")
    cat("Predicted BW at phase midpoint:", round(r$BW_kg, 3), "kg\n")
    cat("Predicted ADWG:                ", round(r$ADWG_g, 1), "g/day\n")
    cat("Predicted days to market:      ", r$d_target, "days\n")
    cat("--------------------------------------------\n")
    cat("MEI:                ", round(r$ep$MEI, 1), "kcal/bird/day\n")
    cat("Heat Production:    ", round(r$ep$HP, 1),  "kcal/bird/day\n")
    cat("Retained Energy:    ", round(r$ep$RE, 1),  "kcal/bird/day\n")
    cat("  as Fat (REF):     ", round(r$ep$REF, 1), "kcal/bird/day\n")
    cat("  as Protein (REP): ", round(r$ep$REP, 1), "kcal/bird/day\n")
    cat("--------------------------------------------\n")
    cat("HP as % of MEI:     ", round(r$ep$HP / r$ep$MEI * 100, 1), "%\n")
    cat("RE as % of MEI:     ", round(r$ep$RE / r$ep$MEI * 100, 1), "%\n")
    cat("--------------------------------------------\n")
    cat("Total feed to market:", r$fc$total_feed_kg, "kg/bird\n")
    cat("Est. N excretion:    ", r$n_excretion, "kg/bird/cycle\n")
    cat("\nNOTE: Parameters are from literature. Experimental validation\n")
    cat("using PhD Study 2 and Study 3 data is ongoing (2026-2027).\n")
  })

  output$growth_plot <- renderPlot({
    req(results())
    sp <- results()$sp
    mwt_g <- as.numeric(gsub(" kg", "", input$market_wt)) * 1000
    days  <- 0:70

    bw_vec <- sapply(days, function(t) gompertz_bw(t, sp$A, sp$B, sp$t_star))
    df <- data.frame(Day = days, BW_g = bw_vec)

    d_tgt <- results()$d_target

    ggplot(df, aes(x = Day, y = BW_g / 1000)) +
      geom_line(color = "#1a6b9a", linewidth = 1.4) +
      geom_hline(yintercept = mwt_g / 1000, linetype = "dashed",
                 color = "#E84855", linewidth = 0.9) +
      geom_vline(xintercept = d_tgt, linetype = "dotted",
                 color = "#F18F01", linewidth = 0.9) +
      annotate("text", x = d_tgt + 1.5, y = 0.1,
               label = paste0("Day ", d_tgt), color = "#F18F01", size = 4) +
      annotate("text", x = 5, y = mwt_g / 1000 + 0.05,
               label = paste0("Target: ", input$market_wt),
               color = "#E84855", size = 4) +
      labs(x = "Age (days)", y = "Body Weight (kg)",
           title = paste0("Predicted Growth Curve: ", input$strain),
           subtitle = "Gompertz function | Parameters from literature (to be updated with experimental data)") +
      theme_minimal(base_size = 12) +
      theme(plot.title = element_text(face = "bold"))
  })

  output$param_table <- renderDT({
    req(results())
    sp <- results()$sp
    df <- data.frame(
      Parameter = c("A (asymptote, g)", "B (rate)", "t* (max growth, d)",
                    "Maint. factor", "Fat proportion", "Protein proportion"),
      Value = c(sp$A, sp$B, sp$t_star, sp$maint_factor,
                sp$fat_prop, sp$protein_prop)
    )
    datatable(df, options = list(dom = 't', paging = FALSE),
              rownames = FALSE, class = "compact stripe")
  })
}

# ---- RUN ----------------------------------------------------
shinyApp(ui = ui, server = server)
