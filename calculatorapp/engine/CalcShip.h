// CalcShip.h -- MacStatusBar&Dock 1.8.9.9 (F43): our Calculator app on iPadOS 15-17 (iPadOS 18 has Apple's own).
// Hold switch (Rule B, ONE): 1 = the package stages the app (usr/lib/MacStatusBarAndDock/Calculator.app) and the postinst registers a copy on
// iPadOS 15, 16 and 17 (on for everyone, no Settings switch: a basic Mac app); 0 = no app staged, nothing registered (as 1.8.9.8).
// The top Makefile reads this line (MSBD_CALC); tools/test-calculatorpkg.sh checks the package and the install scripts.
#pragma once
#define MSBD_CALCULATOR_SHIPPED 1
