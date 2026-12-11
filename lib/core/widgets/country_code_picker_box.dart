import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl_phone_field/countries.dart';
import 'package:intl_phone_field/country_picker_dialog.dart';

/// Country code library box (9 Dec 2026) - intl_phone_field ki country list + search dialog.
/// Tap -> sab countries (flag + naam + code) search ke saath. Chuna hua code [controller] mein
/// "+91" jaise likha jaata hai, isliye purana logic (OtpApi.phoneForServer(dialController.text, ...))
/// bina badle chalta rehta hai.
class CountryCodePickerBox extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<Country>? onChanged;
  final bool enabled;
  final double? width;
  final double? height;

  /// Default country (ISO code) jab controller khaali ho
  final String initialCountryCode;

  const CountryCodePickerBox({
    super.key,
    required this.controller,
    this.onChanged,
    this.enabled = true,
    this.width,
    this.height,
    this.initialCountryCode = 'IN',
  });

  @override
  State<CountryCodePickerBox> createState() => _CountryCodePickerBoxState();
}

class _CountryCodePickerBoxState extends State<CountryCodePickerBox> {
  late Country _selected;

  @override
  void initState() {
    super.initState();
    _selected = _fromDialCode(widget.controller.text) ??
        countries.firstWhere(
          (c) => c.code == widget.initialCountryCode,
          orElse: () => countries.firstWhere((c) => c.code == 'IN'),
        );
    final text = "+${_selected.dialCode}";
    if (widget.controller.text != text) {
      widget.controller.text = text;
    }
  }

  /// "+91" / "91" -> Country (ek code ke kai desh hon to pehle default wala, jaise +91 = India)
  Country? _fromDialCode(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty) return null;
    final matches = countries.where((c) => c.dialCode == d).toList();
    if (matches.isEmpty) return null;
    return matches.firstWhere(
      (c) => c.code == widget.initialCountryCode,
      orElse: () => matches.first,
    );
  }

  Future<void> _openPicker() async {
    FocusScope.of(context).unfocus();
    await showDialog(
      context: context,
      builder: (ctx) => CountryPickerDialog(
        languageCode: 'en',
        searchText: 'Search country',
        countryList: countries,
        filteredCountries: countries,
        selectedCountry: _selected,
        onCountryChanged: (country) {
          if (!mounted) return;
          setState(() => _selected = country);
          widget.controller.text = "+${country.dialCode}";
          widget.onChanged?.call(country);
        },
        style: PickerDialogStyle(
          backgroundColor: Colors.white,
          countryCodeStyle: GoogleFonts.outfit(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: const Color(0xff101C16),
          ),
          countryNameStyle: GoogleFonts.outfit(
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
            color: const Color(0xff101C16),
          ),
          searchFieldCursorColor: const Color(0xff101C16),
          searchFieldInputDecoration: InputDecoration(
            hintText: "Search country",
            hintStyle: GoogleFonts.outfit(
              fontSize: 15.sp,
              color: const Color.fromRGBO(0, 0, 0, 0.5),
            ),
            prefixIcon: const Icon(Icons.search, color: Color(0xff101C16)),
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6.r),
              borderSide: const BorderSide(color: Color.fromRGBO(16, 28, 22, 0.6)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6.r),
              borderSide: const BorderSide(color: Color(0xff101C16), width: 1.4),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.enabled ? _openPicker : null,
      borderRadius: BorderRadius.circular(6.r),
      child: Container(
        width: widget.width ?? 104.w,
        height: widget.height ?? 52.h,
        padding: EdgeInsets.symmetric(horizontal: 8.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6.r),
          border: Border.all(color: const Color.fromRGBO(16, 28, 22, 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            kIsWeb
                ? Image.asset(
                    'assets/flags/${_selected.code.toLowerCase()}.png',
                    package: 'intl_phone_field',
                    width: 22.w,
                  )
                : Text(_selected.flag, style: TextStyle(fontSize: 18.sp)),
            SizedBox(width: 4.w),
            Flexible(
              child: Text(
                "+${_selected.dialCode}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xff101C16),
                ),
              ),
            ),
            Icon(Icons.arrow_drop_down, size: 20.sp, color: const Color(0xff101C16)),
          ],
        ),
      ),
    );
  }
}
