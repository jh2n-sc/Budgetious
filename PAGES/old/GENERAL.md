# NOT A PAGE — DO NOT CREATE A PAGE NAMED "GENERAL"

App-wide decisions shared across every page. Not a screen spec.

## Current state
Categories already carry a `colorValue` in the data model and CSV schema, but the UI ignores it (chips use the theme's default container color). Categories have no icon at all.

## Per-category colors
Use each category's stored color for its chip, row, and chart entries so categories are easier to distinguish and more accessible.

## Per-category icons
Add an icon to each category (model + CSV) and show it next to the category name so it is faster to recognize.
