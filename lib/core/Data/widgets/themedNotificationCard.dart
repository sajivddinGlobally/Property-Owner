import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

/// App theme ke 3 main rang (har notification screen yahi use kare)
class NotifTheme {
  static const Color cream = Color(0xFFFFFCEB); // background
  static const Color gold = Color(0xFFA57628); // accent
  static const Color black = Color(0xFF101C16); // text / dark
  static const Color unreadBg = Color(0xFFFFF6E0); // halka gold (unread card)
  static const Color border = Color(0xFFE8E2CF);
  static const Color muted = Color(0x99101C16);

  /// Filter chip (All / Maintenance ...): selected = black + cream text, baaki = border
  static BoxDecoration chip(bool selected) => BoxDecoration(
    color: selected ? black : Colors.transparent,
    borderRadius: BorderRadius.circular(40.r),
    border: Border.all(color: selected ? black : border, width: 1.2),
  );

  static Color chipText(bool selected) => selected ? cream : black;
}

/// Ek jaisa notification card (Owner / Association / Resident / Guard).
/// Unread: halka gold background, gold patti, black icon box + gold icon, gold dot.
/// Read  : white card, cream icon box.
class ThemedNotificationCard extends StatelessWidget {
  final String title;
  final String message;
  final String time;
  final String tag;
  final IconData icon;
  final bool unread;

  /// Jaise "OVERDUE REMINDER" - title ke saath black + gold badge
  final String? badge;
  final VoidCallback? onTap;

  const ThemedNotificationCard({
    super.key,
    required this.title,
    required this.message,
    required this.time,
    required this.tag,
    required this.icon,
    required this.unread,
    this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = unread || (badge != null && badge!.isNotEmpty);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: highlight ? NotifTheme.unreadBg : Colors.white,
          border: Border.all(
            color: highlight
                ? NotifTheme.gold.withOpacity(0.55)
                : NotifTheme.border,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: NotifTheme.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12.r),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4.w,
                  color: highlight ? NotifTheme.gold : Colors.transparent,
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(10.w, 12.h, 12.w, 12.h),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40.w,
                          height: 40.w,
                          decoration: BoxDecoration(
                            color: highlight ? NotifTheme.black : NotifTheme.cream,
                            borderRadius: BorderRadius.circular(10.r),
                            border: highlight
                                ? null
                                : Border.all(color: NotifTheme.border),
                          ),
                          child: Center(
                            child: Icon(
                              icon,
                              size: 20.sp,
                              color: highlight ? NotifTheme.gold : NotifTheme.black,
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: GoogleFonts.outfit(
                                        fontSize: 15.sp,
                                        fontWeight: unread ? FontWeight.w600 : FontWeight.w500,
                                        color: NotifTheme.black,
                                        letterSpacing: -0.2,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        time,
                                        style: GoogleFonts.outfit(
                                          fontSize: 11.5.sp,
                                          fontWeight: FontWeight.w500,
                                          color: NotifTheme.muted,
                                        ),
                                      ),
                                      if (unread) ...[
                                        SizedBox(height: 6.h),
                                        Container(
                                          width: 8.w,
                                          height: 8.w,
                                          decoration: const BoxDecoration(
                                            color: NotifTheme.gold,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                              if (badge != null && badge!.isNotEmpty) ...[
                                SizedBox(height: 5.h),
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                                  decoration: BoxDecoration(
                                    color: NotifTheme.black,
                                    borderRadius: BorderRadius.circular(4.r),
                                  ),
                                  child: Text(
                                    badge!.toUpperCase(),
                                    style: GoogleFonts.outfit(
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.w700,
                                      color: NotifTheme.gold,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              ],
                              if (message.isNotEmpty) ...[
                                SizedBox(height: 5.h),
                                Text(
                                  message,
                                  style: GoogleFonts.outfit(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w400,
                                    color: NotifTheme.black.withOpacity(0.72),
                                    letterSpacing: -0.1,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                              SizedBox(height: 8.h),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                                decoration: BoxDecoration(
                                  color: NotifTheme.gold.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20.r),
                                ),
                                child: Text(
                                  tag,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w600,
                                    color: NotifTheme.gold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
