# Gravity Sheet

## Where should the sheet open?

I tap the right side of a partly folded phone, and a sheet opens on the left. Would it feel better if the sheet opened under my finger? And if I tap the middle, could the way I’m holding the phone help it choose a side?

I built **Gravity Sheet**, a small Swift prototype, to try those ideas. In the app, Left, Center, and Right all open the same sheet. The three buttons let you change where you tap while keeping the action the same.

## Try the comparison

Start with both switches off and tap each button to see where the system places the sheet in your layout. Then open Settings with the gear.

- **Same side as button** puts the sheet on the tapped side for Left and Right.
- **Which way is down?** uses gravity to favor the half closer to lying flat. With both switches on, the side buttons follow the tap and Center uses gravity. With only gravity on, all three buttons can use it.

A level reading is a clue about the way you’re holding the phone. The prototype doesn’t measure where you’re looking.

## Explore the project

- Open [Gravity Sheet.xcodeproj](<Gravity Sheet/Gravity Sheet.xcodeproj>) in Xcode and run the app on an iPhone Duo or its simulator. The deployment target is iOS 27.1. The tap and gravity rules are in Placement.swift. The screens and sheet presentation are in Lab.swift.
- [View the design decision trees](decision-trees.pdf). These sketches explore the sheet placement and an alternative that moves the button itself.

Created by **Wouldn’t It Be Great**

Copyright © 2026 Wouldn’t It Be Great. All rights reserved.
