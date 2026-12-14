// lib/widgets/address_form.dart
//
// Delivery address form with cascading PSGC pickers:
// Region → Province → City/Municipality → Barangay (+ street, recipient, phone).
// Falls back to manual text entry if the PSGC API cannot be reached.

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/shipping_address.dart';
import '../services/psgc_service.dart';
import '../theme/app_theme.dart';

class AddressForm extends StatefulWidget {
  final ShippingAddress initial;
  final ValueChanged<ShippingAddress> onChanged;
  final bool showRecipient;

  const AddressForm({
    super.key,
    required this.initial,
    required this.onChanged,
    this.showRecipient = true,
  });

  @override
  State<AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<AddressForm> {
  static final PsgcService _psgc = PsgcService();

  late ShippingAddress _address;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _street;
  late final TextEditingController _postal;
  // Manual fallback controllers.
  late final TextEditingController _manualRegion;
  late final TextEditingController _manualProvince;
  late final TextEditingController _manualCity;
  late final TextEditingController _manualBarangay;

  List<PsgcPlace> _regions = [];
  List<PsgcPlace> _provinces = [];
  List<PsgcPlace> _cities = [];
  List<PsgcPlace> _barangays = [];

  String? _loading; // which level is loading
  bool _manualMode = false;

  bool get _isNcr => _address.regionCode == PsgcService.ncrRegionCode;

  @override
  void initState() {
    super.initState();
    _address = widget.initial;
    _name = TextEditingController(text: _address.recipientName);
    _phone = TextEditingController(text: _address.phone);
    _street = TextEditingController(text: _address.street);
    _postal = TextEditingController(text: _address.postalCode);
    _manualRegion = TextEditingController(text: _address.regionName);
    _manualProvince = TextEditingController(text: _address.provinceName);
    _manualCity = TextEditingController(text: _address.cityName);
    _manualBarangay = TextEditingController(text: _address.barangayName);
    _bootstrap();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _street,
      _postal,
      _manualRegion,
      _manualProvince,
      _manualCity,
      _manualBarangay,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _emit(ShippingAddress next) {
    setState(() => _address = next);
    widget.onChanged(next);
  }

  Future<void> _run(String level, Future<void> Function() task) async {
    setState(() => _loading = level);
    try {
      await task();
    } catch (e) {
      debugPrint('[Melgardo] PSGC error: $e');
      if (mounted && _regions.isEmpty) setState(() => _manualMode = true);
    } finally {
      if (mounted) setState(() => _loading = null);
    }
  }

  Future<void> _bootstrap() async {
    await _run('region', () async {
      _regions = await _psgc.getRegions();
      final a = _address;
      if (a.regionCode.isNotEmpty) {
        _provinces = await _psgc.getProvinces(a.regionCode);
        if (a.provinceCode.isNotEmpty) {
          _cities = await _psgc.getCitiesByProvince(a.provinceCode);
        } else if (_isNcr) {
          _cities = await _psgc.getCitiesByRegion(a.regionCode);
        }
        if (a.cityCode.isNotEmpty) {
          _barangays = await _psgc.getBarangays(a.cityCode);
        }
      }
    });
  }

  Future<void> _selectRegion(PsgcPlace r) async {
    _emit(
      _address.copyWith(
        regionCode: r.code,
        regionName: r.name,
        islandGroup: r.islandGroup,
        provinceCode: '',
        provinceName: '',
        cityCode: '',
        cityName: '',
        barangayCode: '',
        barangayName: '',
      ),
    );
    setState(() {
      _provinces = [];
      _cities = [];
      _barangays = [];
    });
    if (r.code == PsgcService.ncrRegionCode) {
      await _run(
        'city',
        () async => _cities = await _psgc.getCitiesByRegion(r.code),
      );
    } else {
      await _run(
        'province',
        () async => _provinces = await _psgc.getProvinces(r.code),
      );
    }
  }

  Future<void> _selectProvince(PsgcPlace p) async {
    _emit(
      _address.copyWith(
        provinceCode: p.code,
        provinceName: p.name,
        cityCode: '',
        cityName: '',
        barangayCode: '',
        barangayName: '',
      ),
    );
    setState(() {
      _cities = [];
      _barangays = [];
    });
    await _run(
      'city',
      () async => _cities = await _psgc.getCitiesByProvince(p.code),
    );
  }

  Future<void> _selectCity(PsgcPlace c) async {
    _emit(
      _address.copyWith(
        cityCode: c.code,
        cityName: c.name,
        barangayCode: '',
        barangayName: '',
      ),
    );
    setState(() => _barangays = []);
    await _run(
      'barangay',
      () async => _barangays = await _psgc.getBarangays(c.code),
    );
  }

  void _selectBarangay(PsgcPlace b) {
    _emit(_address.copyWith(barangayCode: b.code, barangayName: b.name));
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showRecipient) ...[
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'Recipient Full Name',
              prefixIcon: Icon(
                Icons.person_outline,
                size: 18,
                color: AppColors.charcoal,
              ),
            ),
            validator: _required,
            onChanged: (v) => _emit(_address.copyWith(recipientName: v)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              hintText: 'Mobile Number (09XX XXX XXXX)',
              prefixIcon: Icon(
                Icons.phone_outlined,
                size: 18,
                color: AppColors.charcoal,
              ),
            ),
            validator: (v) {
              final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.length < 10 || digits.length > 12) {
                return 'Enter a valid PH mobile number';
              }
              return null;
            },
            onChanged: (v) => _emit(_address.copyWith(phone: v)),
          ),
          const SizedBox(height: 12),
        ],
        if (_manualMode) ..._manualFields() else ..._psgcFields(),
        const SizedBox(height: 12),
        TextFormField(
          controller: _street,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            hintText: 'House No., Street, Subdivision / Building',
            prefixIcon: Icon(
              Icons.home_outlined,
              size: 18,
              color: AppColors.charcoal,
            ),
          ),
          validator: _required,
          onChanged: (v) => _emit(_address.copyWith(street: v)),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _postal,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Postal Code (optional)',
            prefixIcon: Icon(
              Icons.markunread_mailbox_outlined,
              size: 18,
              color: AppColors.charcoal,
            ),
          ),
          onChanged: (v) => _emit(_address.copyWith(postalCode: v)),
        ),
      ],
    );
  }

  List<Widget> _psgcFields() {
    return [
      _PickerField(
        label: 'Region',
        value: _address.regionName,
        loading: _loading == 'region',
        options: _regions,
        onSelected: _selectRegion,
      ),
      if (!_isNcr) ...[
        const SizedBox(height: 12),
        _PickerField(
          label: 'Province',
          value: _address.provinceName,
          loading: _loading == 'province',
          enabled: _address.regionCode.isNotEmpty,
          options: _provinces,
          onSelected: _selectProvince,
        ),
      ],
      const SizedBox(height: 12),
      _PickerField(
        label: 'City / Municipality',
        value: _address.cityName,
        loading: _loading == 'city',
        enabled: _isNcr
            ? _address.regionCode.isNotEmpty
            : _address.provinceCode.isNotEmpty,
        options: _cities,
        onSelected: _selectCity,
      ),
      const SizedBox(height: 12),
      _PickerField(
        label: 'Barangay',
        value: _address.barangayName,
        loading: _loading == 'barangay',
        enabled: _address.cityCode.isNotEmpty,
        options: _barangays,
        onSelected: _selectBarangay,
      ),
    ];
  }

  List<Widget> _manualFields() {
    Widget field(
      String hint,
      TextEditingController c,
      ShippingAddress Function(String) update,
    ) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: hint),
          validator: hint.contains('optional') ? null : _required,
          onChanged: (v) => _emit(update(v)),
        ),
      );
    }

    return [
      Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.offWhite,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.borderGray),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.wifi_off_outlined,
              size: 16,
              color: AppColors.charcoal,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Address list unavailable. Type your address below.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() => _manualMode = false);
                _bootstrap();
              },
              child: Text(
                'Retry',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
            ),
          ],
        ),
      ),
      field(
        'Region (e.g. Davao Region)',
        _manualRegion,
        (v) =>
            _address.copyWith(regionName: v, regionCode: '', islandGroup: ''),
      ),
      field(
        'Province (optional for NCR)',
        _manualProvince,
        (v) => _address.copyWith(provinceName: v),
      ),
      field(
        'City / Municipality',
        _manualCity,
        (v) => _address.copyWith(cityName: v),
      ),
      Padding(
        padding: EdgeInsets.zero,
        child: TextFormField(
          controller: _manualBarangay,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Barangay'),
          validator: _required,
          onChanged: (v) => _emit(_address.copyWith(barangayName: v)),
        ),
      ),
    ];
  }
}

/// Tappable field that opens a searchable bottom-sheet list.
class _PickerField extends StatelessWidget {
  final String label;
  final String value;
  final bool loading;
  final bool enabled;
  final List<PsgcPlace> options;
  final ValueChanged<PsgcPlace> onSelected;

  const _PickerField({
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
    this.loading = false,
    this.enabled = true,
  });

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<PsgcPlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _SearchList(title: label, options: options),
    );
    if (picked != null) onSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final canOpen = enabled && !loading && options.isNotEmpty;
    return FormField<String>(
      initialValue: value,
      validator: (_) => value.isEmpty ? 'Select a $label' : null,
      builder: (state) {
        return InkWell(
          onTap: canOpen ? () => _open(context) : null,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            isEmpty: value.isEmpty,
            decoration: InputDecoration(
              labelText: label,
              errorText: value.isEmpty ? state.errorText : null,
              enabled: enabled,
              suffixIcon: loading
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.black,
                        ),
                      ),
                    )
                  : const Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.charcoal,
                    ),
            ),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.black),
            ),
          ),
        );
      },
    );
  }
}

class _SearchList extends StatefulWidget {
  final String title;
  final List<PsgcPlace> options;

  const _SearchList({required this.title, required this.options});

  @override
  State<_SearchList> createState() => _SearchListState();
}

class _SearchListState extends State<_SearchList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.options
        .where((o) => o.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderGray,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search ${widget.title.toLowerCase()}…',
                  prefixIcon: const Icon(
                    Icons.search,
                    size: 18,
                    color: AppColors.charcoal,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, i) => ListTile(
                  title: Text(
                    filtered[i].name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.black,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, filtered[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
