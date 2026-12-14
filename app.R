library(shiny)
library(ggplot2)
library(ggiraph)
source("functions.R")

teal = "#2F7F7B"


ui = fluidPage(
  tags$html(lang = "en"),
  tags$head(tags$title("Residue Explorer - ThinTin Toy Traders")),
  includeCSS("www/styles.css"),
  div(id = "header", h1("Residue Explorer")),
  sidebarLayout(
    sidebarPanel(
      fileInput("file", "Upload data file (.csv)", accept = ".csv"),
      selectInput("product", "Product", choices = NULL),
      dateRangeInput("dates", "Date range"),
      numericInput("run_threshold", "Run limit (results above this, in a row)", 70),
      numericInput("run_length", "Run length (number in a row)", 3, min = 1),
      numericInput("single_threshold", "Single result limit", 140),
      checkboxGroupInput(
        "remove",
        "Flagged results to remove from the analysis below",
        choices = NULL
      )
    ),
    mainPanel(
      h2("Results over time"),
      girafeOutput("series"),
      h3("Clicked results (row 1 of the file is the header)"),
      tableOutput("clicked"),
      h2("Residue summary (without removed results)"),
      textOutput("zeros"),
      girafeOutput("density"),
      textOutput("ad")
    )
  )
)


server = function(input, output, session) {
  data = reactive({
    req(input$file)
    d = tryCatch(
      read.csv(input$file$datapath, check.names = FALSE),
      error = function(e)
        NULL
    )
    validate(
      need(
        !is.null(d) && ncol(d) >= 2 && names(d)[1] == "date",
        "The file must be a CSV with a 'date' column followed by one column of results per product."
      )
    )
    d$date = as.Date(d$date, format = "%Y-%m-%d")
    validate(need(!anyNA(d$date), "The dates must be written as YYYY-MM-DD."))
    validate(need(
      all(sapply(d[-1], function(x)
        is.numeric(x) || all(is.na(x)))),
      "The product columns must contain numbers only."
    ))
    d
  })
  
  
  observeEvent(data(), {
    d = data()
    updateSelectInput(session, "product", choices = names(d)[-1])
    updateDateRangeInput(
      session,
      "dates",
      start = min(d$date),
      end = max(d$date),
      min = min(d$date),
      max = max(d$date)
    )
  })
  
  # results for the chosen product, with flags worked out on all of its days made
  product = reactive({
    d = data()
    req(input$product %in% names(d))
    validate(need(!anyNA(
      c(
        input$run_threshold,
        input$run_length,
        input$single_threshold
      )
    ), "Please enter all three limits."))
    x = data.frame(date = d$date,
                   row = seq_len(nrow(d)) + 1L,
                   value = d[[input$product]])
    x = x[!is.na(x$value), ]
    validate(need(nrow(x) > 0, "This product has no results in the file."))
    x$flag = flag_points(x$value,
                         input$run_threshold,
                         input$run_length,
                         input$single_threshold)
    x
  })
  
  shown = reactive({
    x = product()
    req(input$dates)
    x = x[x$date >= input$dates[1] & x$date <= input$dates[2], ]
    validate(need(
      nrow(x) > 0,
      "This product has no results in the chosen date range."
    ))
    x
  })
  
  observeEvent(shown(), {
    f = shown()[shown()$flag, ]
    updateCheckboxGroupInput(session, "remove", choices = setNames(f$row, sprintf("%s, row %s: %s", f$date, f$row, f$value)))
  })
  
  kept = reactive(shown()[!shown()$row %in% input$remove, ])
  
  positive = reactive({
    p = kept()$value[kept()$value > 0]
    validate(need(
      length(p) >= 8,
      "At least 8 results with positive residue are needed."
    ))
    p
  })
  
  output$series = renderGirafe({
    x = shown()
    x$status = ifelse(x$flag, "Needs investigating", "Within limits")
    g = ggplot(x, aes(date, value, colour = status, shape = status)) +
      geom_hline(
        yintercept = input$run_threshold,
        linetype = "dashed",
        colour = teal
      ) +
      geom_hline(
        yintercept = input$single_threshold,
        linetype = "dotted",
        colour = teal
      ) +
      geom_point_interactive(aes(data_id = row, tooltip = paste(date, value)), size = 3) +
      scale_colour_manual(values = c(
        "Within limits" = "#0072B2",
        "Needs investigating" = "#D55E00"
      )) +
      scale_shape_manual(values = c(
        "Within limits" = 16,
        "Needs investigating" = 17
      )) +
      labs(
        x = "Date",
        y = "Residue (µg per part)",
        colour = NULL,
        shape = NULL,
        caption = "Dashed line: run limit. Dotted line: single result limit."
      ) +
      theme_minimal(base_size = 14) +
      theme(
        text = element_text(colour = teal),
        axis.text = element_text(colour = teal),
        plot.background = element_rect(fill = "#FFFBF5", colour = NA),
        legend.position = "top"
      )
    girafe(ggobj = g,
           options = list(
             opts_hover(css = "stroke: #2F7F7B; stroke-width: 3px;"),
             opts_selection(css = "stroke: #2F7F7B; stroke-width: 3px; r: 7pt;")
           ))
  })
  
  output$clicked = renderTable({
    validate(need(
      length(input$series_selected) > 0,
      "Click a result on the plot to see its date and row."
    ))
    x = shown()[shown()$row %in% input$series_selected, ]
    data.frame(
      Date = as.character(x$date),
      Row = x$row,
      Result = x$value
    )
  })
  
  output$zeros = renderText(paste("Results with exactly zero residue:", sum(kept()$value == 0)))
  
  output$density = renderGirafe({
    g = ggplot(data.frame(value = positive()), aes(value)) +
      geom_density(fill = teal,
                   alpha = 0.3,
                   colour = teal) +
      labs(x = "Positive residue (µg per part)", y = "Density") +
      theme_minimal(base_size = 14) +
      theme(
        text = element_text(colour = teal),
        axis.text = element_text(colour = teal),
        plot.background = element_rect(fill = "#FFFBF5", colour = NA)
      )
    girafe(ggobj = g)
  })
  
  output$ad = renderText(paste(
    "Anderson-Darling p-value (positive results):",
    signif(ad_pvalue(positive()), 3)
  ))
}

shinyApp(ui, server)
