#!/usr/bin/env python3
"""Writes the restaurant menu fixtures: HTML pages, text PDFs, the positioned
text of each and the expected items. Standard library only, and deterministic.
See README.md."""

import html
import json
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PAGE_WIDTH, PAGE_HEIGHT = 612, 792
MARGIN = 18
NAME_INDENT = 10
BODY, HEADER, HEADING, TITLE = 7, 6, 10, 13
RESTAURANT = "Juniper Lane Grill"
HOST = "juniperlanegrill.example"

# ---------------------------------------------------------------- columns
#
# A column is (kind, header lines, width, nutrient). Kinds: "serving",
# "nutrient", "percent" (% daily value), "points" and "allergen". Only
# "serving" and "nutrient" columns reach the expected items; a "nutrient"
# column with no nutrient is one no rule should know.


def column(key, kind, header, width, nutrient=None):
    return {"key": key, "kind": kind, "header": header, "width": width, "nutrient": nutrient}


STANDARD_COLUMNS = [
    column("serving", "serving", ["Serving", "Size (g)"], 32),
    column("energy", "nutrient", ["Calories"], 31, "energy"),
    column("fat", "nutrient", ["Fat", "(g)"], 24, "totalFat"),
    column("sat", "nutrient", ["Saturated", "Fat (g)"], 32, "saturatedFat"),
    column("trans", "nutrient", ["Trans", "Fat (g)"], 26, "transFat"),
    column("chol", "nutrient", ["CHOLES-", "TEROL (mg)"], 38, "cholesterol"),
    column("sodium", "nutrient", ["Sodium", "(mg)"], 28, "sodium"),
    column("carb", "nutrient", ["Carbohydrate", "(g)"], 39, "totalCarbohydrate"),
    column("fibre", "nutrient", ["Fibre", "(g)"], 26, "dietaryFiber"),
    column("sugar", "nutrient", ["Sugars", "(g)"], 28, "totalSugars"),
    column("protein", "nutrient", ["Protein", "(g)"], 28, "protein"),
    column("vita", "percent", ["Vitamin A", "(% DV)"], 32),
    column("vitc", "percent", ["Vitamin C", "(% DV)"], 32),
]

FRENCH_COLUMNS = [
    column("serving", "serving", ["Portion", "(g)"], 34),
    column("energy", "nutrient", ["Calories"], 32, "energy"),
    column("fat", "nutrient", ["Lipides", "(g)"], 30, "totalFat"),
    column("sat", "nutrient", ["Gras", "saturés (g)"], 38, "saturatedFat"),
    column("trans", "nutrient", ["Gras", "trans (g)"], 32, "transFat"),
    column("chol", "nutrient", ["Cholestérol", "(mg)"], 40, "cholesterol"),
    column("sodium", "nutrient", ["Sodium", "(mg)"], 32, "sodium"),
    column("protein", "nutrient", ["Protéines", "(g)"], 34, "protein"),
    column("carb", "nutrient", ["Glucides", "(g)"], 32, "totalCarbohydrate"),
    column("fibre", "nutrient", ["Fibres", "(g)"], 30, "dietaryFiber"),
    column("sugar", "nutrient", ["Sucres", "(g)"], 30, "totalSugars"),
]

# No serving size or saturated fat, a points column, allergen marks, and fibre
# under a header no rule should know.
ALLERGEN_COLUMNS = [
    column("energy", "nutrient", ["Calories"], 32, "energy"),
    column("fat", "nutrient", ["Fat", "(g)"], 28, "totalFat"),
    column("trans", "nutrient", ["Trans", "Fat (g)"], 30, "transFat"),
    column("chol", "nutrient", ["Cholesterol", "(mg)"], 40, "cholesterol"),
    column("sodium", "nutrient", ["Sodium", "(mg)"], 32, "sodium"),
    column("carb", "nutrient", ["Carbohydrate", "(g)"], 42, "totalCarbohydrate"),
    column("fibre", "nutrient", ["Roughage (g)"], 42),
    column("sugar", "nutrient", ["Sugars", "(g)"], 30, "totalSugars"),
    column("protein", "nutrient", ["Protein", "(g)"], 30, "protein"),
    column("points", "points", ["Smart Pts"], 36),
    column("milk", "allergen", ["Milk"], 24),
    column("egg", "allergen", ["Egg"], 24),
    column("wheat", "allergen", ["Wheat"], 28),
]

# Headers printed rotated, with their units in a row of their own.
def rotated_column(key, header, unit, nutrient):
    kind = "nutrient" if nutrient else "serving"
    return {**column(key, kind, header, 30, nutrient), "unit": unit}


ROTATED_COLUMNS = [
    rotated_column("serving", ["Serving Size"], "g", None),
    rotated_column("energy", ["Calories"], "kcal", "energy"),
    rotated_column("fat", ["Total Fat"], "g", "totalFat"),
    rotated_column("sat", ["Saturated Fat"], "g", "saturatedFat"),
    rotated_column("trans", ["Trans Fat"], "g", "transFat"),
    rotated_column("chol", ["CHOLES-", "TEROL"], "mg", "cholesterol"),
    rotated_column("sodium", ["Sodium"], "mg", "sodium"),
    rotated_column("carb", ["Total", "Carbohydrate"], "g", "totalCarbohydrate"),
    rotated_column("fibre", ["Fibre"], "g", "dietaryFiber"),
    rotated_column("sugar", ["Sugars"], "g", "totalSugars"),
    rotated_column("protein", ["Protein"], "g", "protein"),
]

# ---------------------------------------------------------------- menu rows
#
# A row is a name, then the numbers as printed, in VALUE_ORDER. Energy isn't
# typed: it's worked out from fat, carbohydrate and protein. A name with "\n"
# wraps onto a second line; a leading ">" marks an indented sub-row.

VALUE_ORDER = ["serving", "fat", "sat", "trans", "chol", "sodium", "carb", "fibre", "sugar", "protein"]


def row(name, values, **extra):
    sub = name.startswith(">")
    cells = dict(zip(VALUE_ORDER, values.split()))
    cells.update(extra)
    return {"lines": name.lstrip(">").split("\n"), "sub": sub, "cells": cells}


def percent(name, values, vita, vitc):
    return row(name, values, vita=vita, vitc=vitc)


# serving fat sat trans chol sodium carb fibre sugar protein, then % DV A and C
STANDARD_PAGES = [
    [
        ("Starters", [
            percent("Smoked Gouda Spinach Dip", "260 38 17 1 80 1120 46 5 4 18", "35", "10"),
            percent("Crispy Chicken Tenders", "185 22 4 0.2 75 1040 27 2 1 29", "2", "0"),
            percent(">Honey Mustard Dip", "45 15 2.5 0 10 260 9 0 7 1", "0", "0"),
            percent(">Plum Dip", "45 0 0 0 0 210 20 <1 16 0", "0", "2"),
            percent(">Smoky Ranch Dip", "45 19 3 0.5 15 370 2 0 1 1", "2", "0"),
            percent(">Sriracha Mayo", "45 21 3 <1 20 340 3 0 2 1", "0", "0"),
            percent("Bruschetta Flatbread", "230 17 4.5 0 15 890 58 4 6 14", "12", "20"),
            percent("Buffalo Cauliflower Bites", "240 21 3.5 0.1 5 1610 36 5 7 7", "4", "60"),
            percent("Salt and Pepper Dry Ribs", "270 52 19 0.5 175 1480 8 1 0 41", "0", "0"),
            percent("Loaded Waffle Fries with Cheddar, Bacon\nand Green Onion",
                    "410 58 19 1 85 1760 74 8 4 27", "10", "25"),
        ]),
        ("Salads", [
            percent("Juniper House Salad", "240 16 2.5 0 0 310 19 5 10 5", "70", "45"),
            percent("Caesar Salad", "260 36 7 0.3 40 870 21 4 3 12", "80", "40"),
            percent("Roasted Beet and Goat Cheese Salad", "310 27 8 0.1 20 520 31 6 21 11", "40", "30"),
            percent("Thai Peanut Chicken Salad", "430 34 6 0 85 1290 48 7 18 41", "60", "55"),
            percent("Santa Fe Steak Salad", "470 39 11 0.8 105 1180 34 8 9 43", "50", "50"),
            percent("Kale and Quinoa Power Bowl", "380 25 3.5 0 0 640 58 11 12 17", "110", "90"),
            percent("Side Caesar", "120 17 3.5 0.1 15 390 10 2 1 5", "35", "20"),
            percent("Side Garden Greens", "110 9 1.5 0 0 170 8 2 4 2", "30", "20"),
            percent("Strawberry Spinach Salad", "260 22 4 0 10 360 27 5 18 8", "90", "70"),
            percent("Chicken Noodle Soup", "340 6 1.5 0 45 1090 22 2 3 17", "45", "6"),
        ]),
    ],
    [
        ("Burgers", [
            percent("Lane Classic Burger", "285 36 13 1.5 105 1030 45 3 9 35", "10", "8"),
            percent("Bacon Cheddar Burger", "320 48 19 2 140 1470 46 3 9 44", "15", "8"),
            percent("Mushroom Swiss Burger", "330 43 16 1.5 120 1180 47 3 8 42", "10", "4"),
            percent("Blackened Blue Burger", "310 45 17 1.5 125 1390 46 3 10 40", "10", "6"),
            percent("Double Stack Smash Burger with Pickled\nRed Onion and Lane Sauce",
                    "390 62 25 3 185 1720 49 3 11 58", "15", "6"),
            percent("Crispy Chicken Sandwich", "300 33 6 0.2 85 1520 62 4 8 34", "6", "10"),
            percent("Grilled Chicken Club", "295 27 8 0.2 115 1340 44 3 7 46", "10", "12"),
            percent("Black Bean Veggie Burger", "280 24 7 0 20 1110 63 10 9 21", "20", "15"),
            percent("Pulled Pork Sandwich", "310 26 8 0.2 95 1680 66 3 24 36", "4", "6"),
            percent("Sweet Potato Fries", "150 18 2.5 0 0 410 48 6 14 3", "160", "25"),
        ]),
        ("Mains", [
            percent("Grilled Sirloin 6 oz", "170 14 5 0.6 95 560 1 0 0 42", "0", "0"),
            percent("Ribeye 12 oz", "340 58 24 3 200 780 1 0 0 68", "2", "0"),
            percent("Maple Glazed Salmon", "220 24 5 <1 95 620 18 0 15 36", "6", "4"),
            percent("Lemon Herb Chicken", "240 16 4 0.1 135 920 6 1 2 52", "4", "20"),
            percent("Baby Back Ribs Half Rack", "380 55 20 1 185 1590 42 2 34 46", "8", "8"),
            percent("Fish and Chips", "430 46 5 0.3 70 1240 82 7 4 34", "2", "30"),
            percent("Butter Chicken Rice Bowl", "520 31 14 0.8 130 1650 96 5 12 44", "35", "15"),
            percent("Shrimp Linguine", "460 33 15 1 230 1380 79 5 6 37", "25", "20"),
            percent("Wild Mushroom Risotto", "400 29 14 0.8 60 1290 74 4 3 17", "15", "4"),
            percent("Mac and Cheese", "440 44 25 1.5 120 1560 68 3 9 29", "30", "0"),
        ]),
    ],
    [
        ("Desserts", [
            percent("Skillet Cookie", "210 38 20 0.8 85 430 112 4 70 10", "20", "0"),
            percent("Sticky Toffee Pudding", "230 31 18 1 110 510 96 2 71 7", "20", "0"),
            percent("New York Cheesecake", "170 36 21 1.5 160 390 46 1 34 9", "25", "2"),
            percent("Triple Chocolate Brownie", "190 34 16 0.3 90 320 84 5 61 9", "10", "0"),
            percent("Apple Crumble", "240 18 9 0.3 40 270 79 4 49 4", "10", "8"),
            percent("Vanilla Bean Gelato", "120 9 6 0.2 35 80 29 0 26 5", "8", "0"),
            percent("Lemon Tart", "140 22 13 0.7 140 210 51 1 33 6", "15", "15"),
            percent("Seasonal Fruit Cup", "180 <1 0 0 0 10 24 3 19 2", "15", "110"),
            percent("Peanut Butter Pie", "160 39 17 0.2 45 320 49 3 34 12", "10", "0"),
            percent("Warm Cinnamon Donuts", "140 24 11 0.2 35 390 68 2 28 7", "4", "0"),
        ]),
        ("Drinks", [
            percent("House Lemonade", "355 0 0 0 0 30 38 0 36 0", "0", "30"),
            percent("Raspberry Iced Tea", "355 0 0 0 0 25 31 0 30 0", "0", "4"),
            percent("Strawberry Milkshake", "450 27 17 1 110 330 93 1 82 15", "25", "40"),
            percent("Chocolate Milkshake", "450 30 19 1 115 410 101 3 88 16", "25", "2"),
            percent("Mango Smoothie", "450 2 1 0 5 90 66 3 58 6", "35", "90"),
            percent("Orange Juice", "300 0 0 0 0 10 32 1 26 2", "8", "130"),
            percent("Caffè Latte", "350 7 4.5 0.2 30 150 16 0 15 10", "12", "2"),
            percent("Hot Chocolate", "350 12 8 0.3 40 220 44 2 38 11", "15", "2"),
            percent("Iced Coffee", "400 4 2.5 0 15 65 18 0 17 3", "4", "0"),
            percent("Sparkling Apple Cider", "355 0 0 0 0 20 37 0 34 0", "0", "2"),
        ]),
    ],
]

FRENCH_PAGES = [
    [
        ("Déjeuners", [
            row("Œufs bénédictine classiques", "310 39 15 0,8 425 1460 38 2 3 27"),
            row("Omelette aux champignons et fromage", "290 33 13 0,6 510 890 7 1 3 29"),
            row("Crêpes au sirop d’érable", "260 16 6 0,3 95 720 92 3 34 13"),
            row("Pain doré brioché aux bleuets", "280 19 8 0,4 210 540 78 3 31 15"),
            row("Bol de gruau aux pommes", "340 7 1,5 0 0 180 64 7 24 10"),
            row("Assiette du bûcheron", "480 54 18 1 590 2130 71 5 14 46"),
            row("Yogourt, granola et petits fruits", "250 9 3 0,1 15 110 46 4 27 12"),
        ]),
        ("Salades et bols", [
            row("Salade César au poulet grillé", "320 27 6 0,4 105 980 18 3 2 39"),
            row("Salade de chèvre chaud", "270 24 9 0,2 30 510 21 4 12 13"),
            row("Bol de saumon et riz", "430 22 4 0,1 60 870 72 4 9 31"),
            row("Bol végétarien au tofu", "400 18 2,5 0 0 760 61 9 11 22"),
            row("Soupe à l’oignon gratinée", "350 14 8 0,5 40 1680 29 2 9 15"),
            row("Potage du jour", "250 5 2 0,1 10 790 21 3 6 4"),
        ]),
        ("Sandwichs et plats", [
            row("Sandwich au bœuf fumé", "300 24 9 1,2 110 1890 42 3 4 38"),
            row("Burger de la maison", "295 37 14 1,6 110 1090 44 3 8 35"),
            row("Poutine traditionnelle", "420 44 18 1,8 75 2210 86 7 4 24"),
            row("Pâtes à la bolognaise", "450 23 8 0,7 70 1120 82 6 11 33"),
            row("Truite aux amandes", "230 26 4,5 0 95 430 6 2 1 37"),
            row("Tarte au sucre", "130 19 9 0,4 55 210 66 1 47 4"),
            row("Mousse à l’érable", "110 17 11 0,6 90 60 26 0 23 3"),
        ]),
    ],
]


# Sizes under their dish: (section, [(dish, [(size, values)])]). A dish is
# printed only beside its first size.
SIZE_PAGES = [
    ("STARTERS", [
        ("CORN FRITTERS", [
            ("STARTER SIZE", "190 21 4 0.2 45 620 48 4 7 9"),
            ("DOUBLE ORDER", "380 42 8 0.4 90 1240 96 8 14 18"),
        ]),
        ("BIRCH SMOKED WINGS", [
            ("STARTER SIZE", "240 38 11 0.3 210 1310 6 1 2 44"),
            ("DOUBLE ORDER", "480 76 22 0.6 420 2620 12 2 4 88"),
        ]),
        ("GARLIC RYE TOAST", [(None, "95 11 5 0.1 20 410 34 2 2 6")]),
        ("LOADED BARLEY NACHOS", [
            ("FULL SIZE", "620 71 29 1.4 140 2180 131 15 12 47"),
            ("HALF SIZE", "310 36 15 0.7 70 1090 66 8 6 24"),
        ]),
    ]),
    ("BOWLS + PLATES", [
        ("HARVEST GRAIN BOWL WITH\nROASTED SQUASH", [
            ("ENTRÉE SIZE", "460 19 3 0 0 740 78 12 14 16"),
            ("SIDE SIZE", "230 10 1.5 0 0 370 39 6 7 8"),
        ]),
        ("CEDAR TROUT PLATE", [(None, "410 27 6 0.1 85 690 41 5 6 38")]),
        ("LENTIL MEATBALLS", [
            ("FULL ORDER", "520 24 7 0.1 35 1420 92 16 13 31"),
            ("HALF ORDER", "260 12 3.5 <1 18 710 46 8 7 16"),
        ]),
    ]),
]


def allergen(name, values, points, marks):
    """values: fat trans chol sodium carb fibre sugar protein; marks: M, E, W."""
    fat, trans, chol, sodium, carb, fibre, sugar, protein = values.split()
    cells = {"fat": fat, "trans": trans, "chol": chol, "sodium": sodium, "carb": carb,
             "fibre": fibre, "sugar": sugar, "protein": protein, "points": points}
    for letter, key in (("M", "milk"), ("E", "egg"), ("W", "wheat")):
        if letter in marks:
            cells[key] = "X"
    return {"lines": [name], "sub": False, "cells": cells}


ALLERGEN_PAGES = [
    [
        ("Breakfast", [
            allergen("Sunrise Skillet", "41 0.4 410 1620 48 5 4 32", "19", "ME"),
            allergen("Two Egg Plate", "26 0.3 385 940 39 3 5 21", "12", "MEW"),
            allergen("Buttermilk Pancakes", "14 0.2 80 1010 88 3 19 14", "16", "MEW"),
            allergen("Belgian Waffle with Berries", "22 0.3 110 620 76 4 24 12", "15", "MEW"),
            allergen("Steel Cut Oats", "6 0 0 160 52 7 12 9", "7", ""),
            allergen("Breakfast Wrap", "33 0.3 350 1390 51 4 3 29", "17", "MEW"),
            allergen("Avocado Toast", "21 0 0 560 36 9 3 9", "10", "W"),
        ]),
        ("Lunch", [
            allergen("Turkey Club", "28 0.3 85 1780 52 4 7 37", "17", "EW"),
            allergen("Beef Dip", "31 1.4 120 2140 49 2 4 45", "18", "W"),
            allergen("Grilled Cheese and Tomato Soup", "34 1 80 2060 68 5 14 24", "19", "MW"),
            allergen("Chicken Quesadilla", "36 0.8 125 1530 55 4 4 41", "19", "MW"),
            allergen("Tuna Melt", "32 0.5 70 1270 41 3 5 33", "16", "MEW"),
            allergen("Vegetable Curry Bowl", "19 0 0 1180 79 11 13 14", "14", ""),
        ]),
        ("Dinner", [
            allergen("Roast Turkey Dinner", "24 0.4 140 1810 66 6 16 52", "18", "MW"),
            allergen("Liver and Onions", "22 0.9 520 970 41 4 10 40", "14", "MW"),
            allergen("Country Fried Steak", "46 2 110 2320 71 4 5 33", "24", "MEW"),
            allergen("Baked Haddock", "12 0.1 105 690 23 2 2 35", "8", "MW"),
            allergen("Spaghetti and Meatballs", "29 1.1 95 1490 92 7 15 38", "22", "EW"),
            allergen("Chicken Pot Pie", "44 0.6 90 1350 63 4 7 28", "23", "MEW"),
            allergen("Rice Pudding", "7 0.2 45 190 48 0 29 7", "9", "ME"),
        ]),
    ],
]

# The single-item pages: a heading over a vertical list. Values as printed.
LIST_LABELS = [
    ("Serving Size", "serving", "g"), ("Calories", "energy", ""), ("Fat", "fat", "g"),
    ("Saturated Fat", "sat", "g"), ("Trans Fat", "trans", "g"), ("Cholesterol", "chol", "mg"),
    ("Sodium", "sodium", "mg"), ("Carbohydrate", "carb", "g"), ("Fibre", "fibre", "g"),
    ("Sugars", "sugar", "g"), ("Protein", "protein", "g"),
]
LIST_NUTRIENTS = {c["key"]: c["nutrient"] for c in STANDARD_COLUMNS if c["nutrient"]}

SINGLE_ITEMS = [row("Juniper Chicken Club", "285 31 8 0.2 105 1180 49 4 7 41")]
LIST_ITEMS = [
    row("Cedar Plank Salmon Bowl", "465 27 5 0.1 75 910 68 6 11 36"),
    row("Smokehouse Poutine", "390 46 17 1.2 90 1840 77 6 5 28"),
    row("Maple Pecan Square", "95 21 8 0.2 35 150 47 2 31 4"),
]

# ---------------------------------------------------------------- values


def number(text):
    """As `LabelNumber.parse` reads a cell: "<1" is the upper bound, 1."""
    return float(text.lstrip("<").replace(",", "."))


def energy_text(cells):
    kcal = 9 * number(cells["fat"]) + 4 * number(cells["carb"]) + 4 * number(cells["protein"])
    step = 10 if kcal >= 100 else 5
    return str(int(kcal / step + 0.5) * step)


def rows_of(pages):
    return [(section, r) for page in pages for section, rows in page for r in rows]


def check(rows):
    for _, r in rows:
        cells, name = r["cells"], " ".join(r["lines"])
        cells["energy"] = energy_text(cells)
        fat, carb = number(cells["fat"]), number(cells["carb"])
        assert number(cells["trans"]) <= fat, name
        if "sat" in cells:
            assert number(cells["sat"]) <= fat, name
        assert number(cells["sugar"]) <= carb and number(cells["fibre"]) <= carb, name


def expected_item(name, section, cells, nutrient_by_key, serving_unit="g"):
    """Keys in the order `RestaurantMenuItem` declares them; nil fields left out."""
    serving = cells.get("serving")
    text = f"{serving} {serving_unit}" if serving else None
    key = "|".join(" ".join(unicodedata.normalize("NFC", part.lower()).split()) for part in (name, text or ""))
    item = {"key": key, "name": name, "section": section}
    if serving:
        item["servingText"] = text
        item["servingGrams"] = tidy(number(serving))
    item["nutrients"] = {n: tidy(number(cells[k])) for k, n in nutrient_by_key.items() if k in cells}
    return item


def tidy(value):
    return int(value) if value == int(value) else value


# ---------------------------------------------------------------- layout


def run(text, x, y, size, page=0):
    """One run; x is its left edge and y its top. Width is an estimate."""
    return {"text": text, "page": page, "x": round(x, 2), "y": round(y, 2),
            "width": round(0.5 * size * len(text), 2), "height": size}


def rotated_run(text, x, top, size, page=0):
    """A run rotated 90 degrees, reading bottom to top: a tall, narrow box."""
    return {"text": text, "page": page, "x": round(x, 2), "y": round(top, 2),
            "width": size, "height": round(0.5 * size * len(text), 2), "rotated": True}


def rotated_layout(columns, pages, title):
    """A cover page with no table, then a table per page: every header rotated
    and bottom-aligned, a units row below, numbers centred in their columns."""
    name_width = PAGE_WIDTH - 2 * MARGIN - sum(c["width"] for c in columns)
    runs = [run(title, MARGIN, 30, TITLE),
            run("Our kitchen prepares every dish to order.", MARGIN, 80, BODY),
            run("Ask your server about today’s features.", MARGIN, 93, BODY)]
    for index, page in enumerate(pages, start=1):
        runs.append(run(title, MARGIN, 30, TITLE, index))
        header_bottom = 120
        runs.append(run("Menu Item", MARGIN, header_bottom - HEADER, HEADER, index))
        left = MARGIN + name_width
        for c in columns:
            # Lines of one header sit side by side, centred over the column.
            first = left + (c["width"] - (8 * len(c["header"]) - 2)) / 2
            for line, text in enumerate(c["header"]):
                runs.append(rotated_run(text, first + 8 * line, header_bottom - 0.5 * HEADER * len(text),
                                        HEADER, index))
            unit = c["unit"]
            runs.append(run(unit, left + (c["width"] - 0.5 * HEADER * len(unit)) / 2,
                            header_bottom + 4, HEADER, index))
            left += c["width"]
        y = header_bottom + 22
        for section, rows in page:
            runs.append(run(section, MARGIN, y, HEADING, index))
            y += 16
            for r in rows:
                runs.append(run(r["lines"][0], MARGIN, y, BODY, index))
                left = MARGIN + name_width
                for c in columns:
                    value = r["cells"].get(c["key"])
                    if value is not None:
                        runs.append(run(value, left + (c["width"] - 0.5 * BODY * len(value)) / 2, y, BODY, index))
                    left += c["width"]
                for line in r["lines"][1:]:
                    y += 8
                    runs.append(run(line, MARGIN, y, BODY, index))
                y += 13
            y += 8
        assert y < PAGE_HEIGHT - MARGIN, f"page {index} overflows"
    return runs


def sizes_layout(columns, pages, title):
    """A table per page: headers rotated with their units in them, the
    section's name level beside them, and sizes in a column of their own."""
    size_left = MARGIN + 125
    name_width = PAGE_WIDTH - 2 * MARGIN - sum(c["width"] for c in columns)
    runs = []
    for index, (section, dishes) in enumerate(pages):
        runs.append(run(title, MARGIN, 30, TITLE, index))
        header_bottom = 130
        runs.append(run(section, MARGIN, header_bottom - 30, HEADING, index))
        left = MARGIN + name_width
        for c in columns:
            text = f"{' '.join(c['header'])} ({c['unit']})".upper().replace("- ", "")
            runs.append(rotated_run(text, left + (c["width"] - HEADER) / 2,
                                    header_bottom - 0.5 * HEADER * len(text), HEADER, index))
            left += c["width"]
        y = header_bottom + 12
        for dish, sizes in dishes:
            lines = dish.split("\n")
            for number_of_size, (size, values) in enumerate(sizes):
                if number_of_size == 0:
                    for line, text in enumerate(lines):
                        runs.append(run(text, MARGIN, y + 8 * line, BODY, index))
                if size:
                    runs.append(run(size, size_left, y, BODY, index))
                left = MARGIN + name_width
                for c in columns:
                    value = values[c["key"]]
                    runs.append(run(value, left + (c["width"] - 0.5 * BODY * len(value)) / 2, y, BODY, index))
                    left += c["width"]
                y += 13 + (8 * (len(lines) - 1) if number_of_size == 0 else 0)
        assert y < PAGE_HEIGHT - MARGIN, f"page {index} overflows"
    return runs


def table_layout(columns, pages, title, first_header):
    """The runs of a table menu: title, header block and sections on each page."""
    name_width = PAGE_WIDTH - 2 * MARGIN - sum(c["width"] for c in columns)
    runs = []
    for index, page in enumerate(pages):
        runs.append(run(title, MARGIN, 30, TITLE, index))
        header_top = 60
        deepest = max(len(c["header"]) for c in columns)
        runs.append(run(first_header, MARGIN, header_top + (deepest - 1) * 8, HEADER, index))
        right = MARGIN + name_width
        for c in columns:
            # Header lines are centred over the column and bottom-aligned.
            for line, text in enumerate(c["header"]):
                top = header_top + (deepest - len(c["header"]) + line) * 8
                width = 0.5 * HEADER * len(text)
                runs.append(run(text, right + (c["width"] - width) / 2, top, HEADER, index))
            right += c["width"]
        y = header_top + deepest * 8 + 10
        for section, rows in page:
            runs.append(run(section, MARGIN, y, HEADING, index))
            y += 16
            for r in rows:
                x = MARGIN + (NAME_INDENT if r["sub"] else 0)
                runs.append(run(r["lines"][0], x, y, BODY, index))
                right = MARGIN + name_width
                for c in columns:
                    right += c["width"]
                    value = r["cells"].get(c["key"])
                    if value is not None:
                        runs.append(run(value, right - 3 - 0.5 * BODY * len(value), y, BODY, index))
                # A wrapped name's second line sits closer than the next row.
                for line in r["lines"][1:]:
                    y += 8
                    runs.append(run(line, x, y, BODY, index))
                y += 13
            y += 8
        assert y < PAGE_HEIGHT - MARGIN, f"page {index} overflows"
    return runs


def list_rows(cells):
    for label, key, unit in LIST_LABELS:
        if key in cells:
            yield label, f"{cells[key]} {unit}".strip()


def list_layout(items, title):
    """The runs of a page of nutrient lists: a heading per item, then name and
    value on each line."""
    runs = [run(title, 40, 30, TITLE)]
    y = 64
    for _, r in items:
        runs.append(run(r["lines"][0], 40, y, HEADING))
        y += 18
        for label, value in list_rows(r["cells"]):
            runs.append(run(label, 40, y, 9))
            runs.append(run(value, 240, y, 9))
            y += 13
        y += 14
    assert y < PAGE_HEIGHT - MARGIN, "page overflows"
    return runs


# ---------------------------------------------------------------- writers


def pdf_bytes(runs, title):
    """A minimal PDF 1.4: uncompressed Helvetica text, one stream per page."""
    pages = max(r["page"] for r in runs) + 1
    # Objects 1 to 4 are the catalog, page tree, font and info; then a page
    # and its content stream for each page.
    kids = " ".join(f"{5 + 2 * i} 0 R" for i in range(pages))
    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        f"<< /Type /Pages /Kids [{kids}] /Count {pages} >>".encode(),
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
        b"<< /Title (" + pdf_string(title) + b") /CreationDate (D:20260101000000Z) >>",
    ]
    for page in range(pages):
        content = b"".join(pdf_text(r) for r in runs if r["page"] == page)
        objects.append(
            f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {PAGE_WIDTH} {PAGE_HEIGHT}] "
            f"/Resources << /Font << /F1 3 0 R >> >> /Contents {6 + 2 * page} 0 R >>".encode()
        )
        objects.append(f"<< /Length {len(content)} >>\nstream\n".encode() + content + b"endstream")
    out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
    offsets = []
    for index, body in enumerate(objects, start=1):
        offsets.append(len(out))
        out += f"{index} 0 obj\n".encode() + body + b"\nendobj\n"
    xref = len(out)
    out += f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode()
    out += "".join(f"{offset:010d} 00000 n \n" for offset in offsets).encode()
    out += f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R /Info 4 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode()
    return bytes(out)


def pdf_text(r):
    """One run's drawing operators. A rotated run's text matrix turns the
    baseline upwards, so its glyphs' tops point left."""
    if r.get("rotated"):
        place = f"{r['width']} Tf 0 1 -1 0 {r['x'] + 0.8 * r['width']:.2f} {PAGE_HEIGHT - r['y'] - r['height']:.2f} Tm"
    else:
        place = f"{r['height']} Tf {r['x']:.2f} {PAGE_HEIGHT - r['y'] - 0.8 * r['height']:.2f} Td"
    return f"BT /F1 {place} (".encode() + pdf_string(r["text"]) + b") Tj ET\n"


def pdf_string(text):
    data = text.encode("cp1252")
    return data.replace(b"\\", b"\\\\").replace(b"(", b"\\(").replace(b")", b"\\)")


STYLE = """body { font-family: -apple-system, Helvetica, sans-serif; margin: 16px; }
h1 { font-size: 24px; }
h2 { font-size: 18px; margin: 20px 0 6px; }
table { border-collapse: collapse; font-size: 11px; }
th, td { border: 1px solid #ccc; padding: 2px 4px; text-align: right; }
th:first-child, td:first-child { text-align: left; }
th { vertical-align: bottom; }
td.sub { padding-left: 18px; }
dl { display: grid; grid-template-columns: 12em 8em; font-size: 14px; row-gap: 2px; }
dd { margin: 0; }
.row { display: flex; font-size: 14px; }
.row span:first-child { width: 12em; }"""


def document(title, lang, body):
    return (f'<!DOCTYPE html>\n<html lang="{lang}">\n<head>\n<meta charset="utf-8">\n'
            f'<meta name="viewport" content="width=device-width, initial-scale=1">\n'
            f"<title>{html.escape(title)}</title>\n<style>\n{STYLE}\n</style>\n</head>\n<body>\n"
            f"<h1>{html.escape(title)}</h1>\n{body}</body>\n</html>\n")


def header_cells(columns, first_header):
    headers = [[first_header]] + [c["header"] for c in columns]
    return "".join("<th>" + "<br>".join(html.escape(t) for t in lines) + "</th>" for lines in headers)


def row_cells(columns, r):
    name = "<br>".join(html.escape(t) for t in r["lines"])
    sub = ' class="sub"' if r["sub"] else ""
    return f"<td{sub}>{name}</td>" + "".join(
        f"<td>{html.escape(r['cells'].get(c['key'], ''))}</td>" for c in columns)


def static_tables(columns, pages, first_header):
    body = ""
    for page in pages:
        for section, rows in page:
            body += f"<h2>{html.escape(section)}</h2>\n<table>\n<thead><tr>{header_cells(columns, first_header)}</tr></thead>\n<tbody>\n"
            body += "".join(f"<tr>{row_cells(columns, r)}</tr>\n" for r in rows)
            body += "</tbody>\n</table>\n"
    return body


def scripted_tables(columns, pages, first_header):
    """The same tables built from inline JSON on DOMContentLoaded, so reading
    the page proves its JavaScript ran."""
    menu = {
        "header": [[first_header]] + [c["header"] for c in columns],
        "sections": [
            {"title": section, "rows": [
                {"sub": r["sub"], "name": r["lines"], "values": [r["cells"].get(c["key"], "") for c in columns]}
                for r in rows]}
            for page in pages for section, rows in page],
    }
    data = json.dumps(menu, ensure_ascii=False).replace("<", "\\u003c")
    return f"""<div id="menu"></div>
<script id="data" type="application/json">{data}</script>
<script>
document.addEventListener("DOMContentLoaded", () => {{
  const menu = JSON.parse(document.getElementById("data").textContent);
  const add = (parent, tag) => parent.appendChild(document.createElement(tag));
  const lines = (cell, texts) => texts.forEach((text, i) => {{
    if (i > 0) add(cell, "br");
    cell.appendChild(document.createTextNode(text));
  }});
  const root = document.getElementById("menu");
  for (const section of menu.sections) {{
    add(root, "h2").textContent = section.title;
    const table = add(root, "table");
    const head = add(add(table, "thead"), "tr");
    menu.header.forEach(texts => lines(add(head, "th"), texts));
    const body = add(table, "tbody");
    for (const row of section.rows) {{
      const tr = add(body, "tr");
      const name = add(tr, "td");
      if (row.sub) name.className = "sub";
      lines(name, row.name);
      for (const value of row.values) add(tr, "td").textContent = value;
    }}
  }}
}});
</script>
"""


def definition_list(r):
    return "<dl>\n" + "".join(f"<dt>{k}</dt><dd>{v}</dd>\n" for k, v in list_rows(r["cells"])) + "</dl>\n"


def div_rows(r):
    return "".join(f'<div class="row"><span>{k}</span><span>{v}</span></div>\n' for k, v in list_rows(r["cells"]))


def write(path, data):
    path = ROOT / path
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(data if isinstance(data, bytes) else data.encode())


def json_text(value):
    return json.dumps(value, ensure_ascii=False, indent=1) + "\n"


def emit(name, kind, runs, items, page_html, title):
    hints = ({"documentTitle": title, "fileName": f"{name}.pdf"} if kind == "pdf"
             else {"pageTitle": title, "host": HOST})
    write(f"pages/{name}.html", page_html)
    write(f"pdfs/{name}.pdf", pdf_bytes(runs, title))
    write(f"positioned/{name}.json", json_text(
        {"kind": kind, "runs": [{k: v for k, v in r.items() if k != "rotated"} for r in runs], "hints": hints}))
    write(f"expected/{name}.json", json_text(items))


# ---------------------------------------------------------------- fixtures


def table_fixture(name, columns, pages, first_header, title, lang="en", tables=static_tables):
    rows = rows_of(pages)
    check(rows)
    nutrients = {c["key"]: c["nutrient"] for c in columns if c["nutrient"]}
    items = [expected_item(" ".join(r["lines"]), section, r["cells"], nutrients) for section, r in rows]
    emit(name, "pdf", table_layout(columns, pages, title, first_header), items,
         document(title, lang, tables(columns, pages, first_header)), title)


def rotated_tables(columns, pages):
    """The HTML form of the rotated layout: vertical headers over a units row."""
    body = ("<style>th span { display: inline-block; writing-mode: vertical-rl; "
            "transform: rotate(180deg); }</style>\n<p>Our kitchen prepares every dish to order.</p>\n")
    heads = "".join("<th><span>" + "<br>".join(html.escape(t) for t in c["header"]) + "</span></th>"
                    for c in columns)
    units = "".join(f"<td>{html.escape(c['unit'])}</td>" for c in columns)
    for page in pages:
        for section, rows in page:
            body += (f"<h2>{html.escape(section)}</h2>\n<table>\n<thead><tr><th>Menu Item</th>{heads}</tr>"
                     f"<tr><td></td>{units}</tr></thead>\n<tbody>\n")
            body += "".join(f"<tr>{row_cells(columns, r)}</tr>\n" for r in rows)
            body += "</tbody>\n</table>\n"
    return body


def rotated_fixture(name, columns, pages, title):
    rows = rows_of(pages)
    check(rows)
    nutrients = {c["key"]: c["nutrient"] for c in columns if c["nutrient"]}
    items = [expected_item(" ".join(r["lines"]), section, r["cells"], nutrients) for section, r in rows]
    emit(name, "pdf", rotated_layout(columns, pages, title), items,
         document(title, "en", rotated_tables(columns, pages)), title)


def sizes_fixture(name, columns, pages, title):
    pages = [(section, [(dish, [(size, row(dish, values)["cells"]) for size, values in sizes])
                        for dish, sizes in dishes]) for section, dishes in pages]
    # The page names each size in full.
    full = [[(section, [{"lines": [" ".join([dish.replace("\n", " ")] + ([size] if size else []))], "sub": False, "cells": cells}
                        for dish, sizes in dishes for size, cells in sizes])] for section, dishes in pages]
    rows = rows_of(full)
    check(rows)
    for (_, r), cells in zip(rows, [cells for _, dishes in pages for _, sizes in dishes for _, cells in sizes]):
        cells.update(r["cells"])
    nutrients = {c["key"]: c["nutrient"] for c in columns if c["nutrient"]}
    items = [expected_item(r["lines"][0], section, r["cells"], nutrients) for section, r in rows]
    emit(name, "pdf", sizes_layout(columns, pages, title), items,
         document(title, "en", rotated_tables(columns, full)), title)


def list_fixture(name, rows, title, markup):
    items = [(r["lines"][0], r) for r in rows]
    check(items)
    expected = [expected_item(heading, heading, r["cells"], LIST_NUTRIENTS) for heading, r in items]
    body = "".join(f"<h2>{html.escape(heading)}</h2>\n{markup(r)}" for heading, r in items)
    emit(name, "webPage", list_layout(items, title), expected, document(title, "en", body), title)


def plain_fixture(name, title, sections):
    """An ordinary page: headings and paragraphs, no nutrition values."""
    runs = [run(title, 40, 30, TITLE)]
    body, y = "", 64
    for heading, lines in sections:
        runs.append(run(heading, 40, y, HEADING))
        body += f"<h2>{html.escape(heading)}</h2>\n"
        y += 18
        for line in lines:
            runs.append(run(line, 40, y, 9))
            body += f"<p>{html.escape(line)}</p>\n"
            y += 13
        y += 14
    emit(name, "webPage", runs, [], document(title, "en", body), title)


def main():
    title = f"{RESTAURANT} Nutrition Guide"
    table_fixture("standard-en", STANDARD_COLUMNS, STANDARD_PAGES, "Menu Item", title, tables=scripted_tables)
    table_fixture("reordered-fr", FRENCH_COLUMNS, FRENCH_PAGES, "Aliment",
                  f"{RESTAURANT} : valeurs nutritives", lang="fr")
    table_fixture("no-serving-allergens", ALLERGEN_COLUMNS, ALLERGEN_PAGES, "Menu Item",
                  f"{RESTAURANT} Nutrition and Allergens")
    # Ten burgers and five mains of the standard menu, on one page.
    burgers, mains = STANDARD_PAGES[1]
    rotated_fixture("rotated-headers", ROTATED_COLUMNS, [[burgers, (mains[0], mains[1][:5])]],
                    f"{RESTAURANT} Nutrition Information")
    sizes_fixture("sizes-under-dishes", ROTATED_COLUMNS, SIZE_PAGES, f"{RESTAURANT} Nutrition by Size")
    list_fixture("item-single", SINGLE_ITEMS, f"{RESTAURANT} Menu Item", definition_list)
    list_fixture("item-lists", LIST_ITEMS, f"{RESTAURANT} Features", div_rows)
    plain_fixture("no-nutrition", f"About {RESTAURANT}", [
        ("Our Story", [
            "Juniper Lane Grill opened in 2014 as a twelve seat diner.",
            "Today we cook for three neighbourhoods from the same recipes.",
        ]),
        ("Hours", ["Monday to Friday: 11 a.m. to 10 p.m.", "Saturday and Sunday: 9 a.m. to 11 p.m."]),
        ("Weekly Specials", ["Tuesday burger night, $14.50", "Friday fish and chips, $17.00"]),
        ("Visit Us", ["40 Juniper Lane", "Reservations for groups of 8 or more: 555-0142"]),
    ])


if __name__ == "__main__":
    main()
