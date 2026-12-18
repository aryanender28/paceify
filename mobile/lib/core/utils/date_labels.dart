import 'package:flutter/material.dart';

import 'date_time_utils.dart';

/// "Today", "Tomorrow", "Yesterday" or a localized short date such as "Fri, Dec 18".
String relativeDayLabel(BuildContext context, DateTime date, {DateTime? now}) =>
    switch (daysBetween(now ?? DateTime.now(), date)) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ => MaterialLocalizations.of(context).formatMediumDate(date),
    };

/// Clock time in the device's 12/24-hour preference.
String formatClock(BuildContext context, DateTime time) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(time),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
