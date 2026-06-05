import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class ScheduleSessionDialog extends StatefulWidget {
  final String customerName;
  final int sessionsCount;
  final String appointmentId;
  final String sessionId;
  final String assigned;

  const ScheduleSessionDialog({
    super.key,
    required this.customerName,
    required this.sessionsCount,
    required this.appointmentId,
    required this.sessionId,
    required this.assigned,
  });

  @override
  State<ScheduleSessionDialog> createState() => _ScheduleSessionDialogState();
}

class _ScheduleSessionDialogState extends State<ScheduleSessionDialog> {
  bool autoApply = false;
  bool loading = false;
  bool showAllSessions = false;

  int intervalDays = 1;

  DateTime? baseDate;
  TimeOfDay? baseTime;

  final TextEditingController intervalController =
  TextEditingController(text: "1");

  late List<DateTime?> sessionDates;
  late List<TimeOfDay?> sessionTimes;
  late List<bool> manualTimeEdited;

  final String _createSessionUrl =
      "https://srv1090011.hstgr.cloud/api/add_sessions/create";

  @override
  void initState() {
    super.initState();
    sessionDates = List<DateTime?>.filled(widget.sessionsCount, null);
    sessionTimes = List<TimeOfDay?>.filled(widget.sessionsCount, null);
    manualTimeEdited = List<bool>.filled(widget.sessionsCount, false);
  }

  // ───────────── HELPERS ─────────────

  bool _isFilled(int index) =>
      sessionDates[index] != null && sessionTimes[index] != null;

  int get _filledCount =>
      List.generate(sessionDates.length, (i) => i)
          .where((i) => _isFilled(i))
          .length;

  int get _emptyCount => widget.sessionsCount - _filledCount;

  // ───────────── FORMATTERS ─────────────

  String _dateText(DateTime? d) =>
      d == null ? "Select date" : DateFormat("dd MMM yyyy").format(d);

  String _uiTime12(TimeOfDay? t) {
    if (t == null) return "Select time";
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, t.hour, t.minute);
    return DateFormat("hh:mm a").format(dt);
  }

  String _apiDate(DateTime d) => DateFormat("yyyy-MM-dd").format(d);

  String _apiTime(TimeOfDay t) =>
      "${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}";

  // ───────────── AUTO APPLY ─────────────

  void _applyDatesOnly() {
    if (baseDate == null) return;
    for (int i = 0; i < widget.sessionsCount; i++) {
      sessionDates[i] = baseDate!.add(Duration(days: i * intervalDays));
    }
    setState(() {});
  }

  void _applyFromBase() {
    if (baseDate == null || baseTime == null) return;
    for (int i = 0; i < widget.sessionsCount; i++) {
      sessionDates[i] = baseDate!.add(Duration(days: i * intervalDays));
      if (!manualTimeEdited[i]) sessionTimes[i] = baseTime;
    }
    setState(() {});
  }

  // ───────────── BUILD PAYLOAD ─────────────

  List<Map<String, dynamic>> _buildSessions() {
    final List<Map<String, dynamic>> list = [];
    for (int i = 0; i < widget.sessionsCount; i++) {
      if (_isFilled(i)) {
        list.add({
          "index": i + 1,
          "date": _apiDate(sessionDates[i]!),
          "time": _apiTime(sessionTimes[i]!),
        });
      }
    }
    return list;
  }

  // ───────────── SAVE ─────────────

  Future<void> _saveSessions() async {
    if (sessionDates[0] == null || sessionTimes[0] == null) {
      _toast("Please select date and time for Session 1");
      return;
    }

    final sessions = _buildSessions();
    setState(() => loading = true);

    final body = {
      "appointmentId": widget.appointmentId,
      "doctorAssigned": widget.assigned,
      "notes": "",
      "sessionId": widget.sessionId,
      "sessions": sessions,
    };

    try {
      final response = await http.post(
        Uri.parse(_createSessionUrl),
        headers: const {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
        body: jsonEncode(body),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data["success"] == true) {
        if (!mounted) return;
        Navigator.pop(context, true);
      } else {
        _toast(data["message"] ?? "Failed");
      }
    } catch (e) {
      _toast("Server error");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ───────────── UI ─────────────

  @override
  Widget build(BuildContext context) {
    // Always show session 1; rest only when expanded
    final int visibleCount = showAllSessions ? widget.sessionsCount : 1;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── HEADER ──
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Schedule Sessions",
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "${widget.customerName}  •  ${widget.sessionsCount} Sessions",
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // ── AUTO APPLY SWITCH ──
              SwitchListTile(
                value: autoApply,
                activeColor: const Color(0xFF2563EB),
                activeTrackColor: const Color(0xFF93C5FD),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  "Auto apply from Session 1",
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                subtitle: const Text("Date interval based scheduling"),
                onChanged: (v) {
                  setState(() => autoApply = v);
                  if (v && baseDate != null) _applyDatesOnly();
                },
              ),

              if (autoApply)
                Row(
                  children: [
                    const Text("Interval (days)"),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 70,
                      child: TextField(
                        controller: intervalController,
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          intervalDays = int.tryParse(v) ?? 1;
                          if (autoApply && baseDate != null) _applyDatesOnly();
                        },
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 14),

              // ── SESSION LIST ──
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: visibleCount,
                  itemBuilder: (_, i) => _sessionCard(i),
                ),
              ),

              // ── VIEW MORE / VIEW LESS ──
              if (widget.sessionsCount > 1) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => showAllSessions = !showAllSessions),
                  icon: Icon(
                    showAllSessions
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                    color: const Color(0xFF2563EB),
                  ),
                  label: Text(
                    showAllSessions
                        ? "View Less"
                        : "View More ($_emptyCount empty • ${widget.sessionsCount} total sessions)",
                    style: const TextStyle(
                      color: Color(0xFF2563EB),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // ── CANCEL / SAVE ──
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF475569),
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Cancel"),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: loading ? null : _saveSessions,
                      child: loading
                          ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text(
                        "Save",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── SESSION CARD ─────────────

  Widget _sessionCard(int index) {
    final bool filled = _isFilled(index);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          // Red border for unfilled, grey for scheduled
          color: filled
              ? const Color(0xFFE5E7EB)
              : const Color(0xFFFCA5A5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Session label + badge ──
          Row(
            children: [
              Text(
                "Session ${index + 1}",
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: filled
                      ? const Color(0xFFDCFCE7) // green bg
                      : const Color(0xFFFEE2E2), // red bg
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  filled ? "Scheduled" : "Not scheduled",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: filled
                        ? const Color(0xFF16A34A) // green text
                        : const Color(0xFFDC2626), // red text
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // ── Date + Time pickers ──
          Row(
            children: [
              Expanded(
                child: _pickerBox(
                  text: _dateText(sessionDates[index]),
                  icon: Icons.calendar_today,
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: sessionDates[index] ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate:
                      DateTime.now().add(const Duration(days: 365)),
                      builder: (context, child) {
                        return Theme(
                          data: Theme.of(context).copyWith(
                            datePickerTheme: const DatePickerThemeData(
                              backgroundColor: Colors.white,
                              headerBackgroundColor: Colors.white,
                              headerForegroundColor: Colors.black,
                              surfaceTintColor: Colors.white,
                            ),
                            colorScheme: const ColorScheme.light(
                              primary: Color(0xFF0D9488),
                              onPrimary: Colors.white,
                              onSurface: Colors.black,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (d != null) {
                      sessionDates[index] = d;
                      if (index == 0) {
                        baseDate = d;
                        if (autoApply) _applyDatesOnly();
                      }
                      setState(() {});
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _pickerBox(
                  text: _uiTime12(sessionTimes[index]),
                  icon: Icons.access_time,
                  onTap: () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: sessionTimes[index] ?? TimeOfDay.now(),
                      builder: (context, child) {
                        return MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(alwaysUse24HourFormat: false),
                          child: Theme(
                            data: Theme.of(context).copyWith(
                              timePickerTheme: const TimePickerThemeData(
                                backgroundColor: Colors.white,
                                hourMinuteTextColor: Colors.black,
                                dayPeriodTextColor: Colors.black,
                                dialHandColor: Color(0xFF0D9488),
                                dialBackgroundColor: Color(0xFFF1F5F9),
                                entryModeIconColor: Colors.black,
                              ),
                              colorScheme: const ColorScheme.light(
                                primary: Color(0xFF0D9488),
                                onPrimary: Colors.white,
                                onSurface: Colors.black,
                              ),
                            ),
                            child: child!,
                          ),
                        );
                      },
                    );
                    if (t != null) {
                      sessionTimes[index] = t;
                      manualTimeEdited[index] = true;
                      if (index == 0) {
                        baseTime = t;
                        if (autoApply) _applyFromBase();
                      }
                      setState(() {});
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────── PICKER BOX ─────────────

  Widget _pickerBox({
    required String text,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(child: Text(text, overflow: TextOverflow.ellipsis)),
            Icon(icon, size: 16, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}