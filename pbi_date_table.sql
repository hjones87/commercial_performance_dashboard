DimDate =
ADDCOLUMNS (
    CALENDAR (
        MIN ( order_sales[order_purchase_timestamp] ),
        MAX ( order_sales[order_purchase_timestamp] )
    ),
    "Year", YEAR ( [Date] ),
    "Month Number", MONTH ( [Date] ),
    "Month Name", FORMAT ( [Date], "MMMM" ),
    "Month Short", FORMAT ( [Date], "MMM" ),
    "Quarter", "Q" & FORMAT ( [Date], "Q" ),
    "Year Quarter", YEAR ( [Date] ) & " Q" & FORMAT ( [Date], "Q" ),
    "Year Month", FORMAT ( [Date], "YYYY-MM" ),
    "Week Number", WEEKNUM ( [Date], 2 ),
    "Day", DAY ( [Date] ),
    "Day Name", FORMAT ( [Date], "DDDD" ),
    "Day Number of Week", WEEKDAY ( [Date], 2 ),
    "Is Weekend",
        IF ( WEEKDAY ( [Date], 2 ) >= 6, "Yes", "No" )
)
