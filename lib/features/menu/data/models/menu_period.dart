import 'package:flutter/material.dart';

enum MenuPeriod { day, night, happyHour }

extension MenuPeriodX on MenuPeriod {
  String get label {
    switch (this) {
      case MenuPeriod.day:
        return 'Day Menu';
      case MenuPeriod.night:
        return 'Night Menu';
      case MenuPeriod.happyHour:
        return 'Happy Hour';
    }
  }

  String get subtitle {
    switch (this) {
      case MenuPeriod.day:
        return 'Items available during the day';
      case MenuPeriod.night:
        return 'Items available at night';
      case MenuPeriod.happyHour:
        return 'Items available for happy hour';
    }
  }

  String get filterColumn {
    switch (this) {
      case MenuPeriod.day:
        return 'available_day';
      case MenuPeriod.night:
        return 'available_night';
      case MenuPeriod.happyHour:
        return 'available_happy_hour';
    }
  }

  IconData get icon {
    switch (this) {
      case MenuPeriod.day:
        return Icons.wb_sunny_rounded;
      case MenuPeriod.night:
        return Icons.nights_stay_rounded;
      case MenuPeriod.happyHour:
        return Icons.local_bar_rounded;
    }
  }
}
