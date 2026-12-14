[README.md](https://github.com/user-attachments/files/36335439/README.md)
# Residue Explorer (ThinTin Toy Traders)

Run: 'shiny::runApp()' in this folder. 
Needs shiny, ggplot2, ggiraph and nortest.

## Decisions
- **Row number** = row in the file as opened in a spreadsheet (header is row 1).
- **Flags** are worked out on all days the product was made, then cut to the date range, so a run is not split by the range.
- **Only days with a result** are used (blank cells dropped before 'flag_points', which stops on missing values). A "run" is consecutive results, not consecutive calendar days.
- **Remove or keep**: tick a flagged result to remove it. Removal changes the zero count, density and test only; it does not redraw the plot, so a clicked selection is not lost (a render redraws the plot and clears the selection).
- **Click alternative**: the tick list gives date, row and value of every flagged result, for keyboard and screen reader users who cannot click.
- **No bookmarking, no sharing, no publishing**: the client said state is not shared.
- **PNG download**: toolbar button of each 'girafe' plot.

## Color blindness
Red and green replaced. Flagged = vermillion #D55E00 triangle, within limits = blue #0072B2 circle (3.75 and 5.03 on cream, above 3:1 for graphics). Shape carries the meaning as well as color (WCAG 1.4.1). Limit lines are dashed and dotted and named in the caption.

## Errors handled
| Cause | Where | Message |
|---|---|---|
| Not a date column first, bad dates, text in results | 'data()' | explains the format |
| Blank limit box (NA) makes 'flag_points' return NA | 'product()' | "Please enter all three limits." |
| Product has no results or none in the range (empty vector) | 'product()', 'shown()' | says so |
| Fewer than 8 positive results: 'ad.test' stops | 'positive()' | "At least 8 results..." |
| Old product name left in the input just after a new file loads | 'req(input$product %in% names(d))' | silent |

## Reactive graph
file -> data -> product (+ product, limits) -> shown (+ dates) -> plot, clicked table, tick list.
shown + ticks -> kept -> zeros, positive -> density, Anderson-Darling.
