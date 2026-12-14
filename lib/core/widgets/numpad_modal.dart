import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class NumpadModal extends StatefulWidget {
  final String title;
  final String subtitle;
  final String unit;
  final double initialValue;
  final ValueChanged<double> onConfirm;

  const NumpadModal({
    super.key,
    required this.title,
    this.subtitle = 'Net kantar değerini giriniz',
    this.unit = 'kg',
    this.initialValue = 0.0,
    required this.onConfirm,
  });

  static Future<double?> show(
    BuildContext context, {
    required String title,
    String subtitle = 'Net kantar değerini giriniz',
    String unit = 'kg',
    double initialValue = 0.0,
  }) {
    return showDialog<double>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: NumpadModal(
          title: title,
          subtitle: subtitle,
          unit: unit,
          initialValue: initialValue,
          onConfirm: (val) => Navigator.of(ctx).pop(val),
        ),
      ),
    );
  }

  @override
  State<NumpadModal> createState() => _NumpadModalState();
}

class _NumpadModalState extends State<NumpadModal> {
  String _input = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialValue > 0) {
      _input = widget.initialValue.toString();
    }
  }

  void _onKey(String val) {
    setState(() {
      if (val == '.') {
        if (!_input.contains('.')) {
          _input = _input.isEmpty ? '0.' : '$_input.';
        }
      } else {
        if (_input == '0') {
          _input = val;
        } else {
          _input += val;
        }
      }
    });
  }

  void _onBackspace() {
    setState(() {
      if (_input.isNotEmpty) {
        _input = _input.substring(0, _input.length - 1);
      }
    });
  }

  void _onClear() {
    setState(() {
      _input = '';
    });
  }

  void _addQuick(double amount) {
    setState(() {
      final current = double.tryParse(_input) ?? 0.0;
      _input = (current + amount).toStringAsFixed(1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final double parsed = double.tryParse(_input) ?? 0.0;

    return Container(
      width: 440,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 24, offset: Offset(0, 10))
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    widget.subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Display Screen (Digital Scale style)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.primaryBlue.withOpacity(0.5), width: 1.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Icon(Icons.scale, color: AppColors.accentCyan, size: 28),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _input.isEmpty ? '0.0' : _input,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                        color: _input.isEmpty ? AppColors.textMuted : AppColors.textPrimary,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.unit,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentCyan,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Quick Presets (Big Bag 1000 kg, 25 kg Bag, etc.)
          Row(
            children: [
              _buildPresetBtn('+25 kg', 25.0),
              const SizedBox(width: 8),
              _buildPresetBtn('+1000 kg', 1000.0),
              const SizedBox(width: 8),
              _buildPresetBtn('1.000 kg (Hedef)', 1000.0, replace: true),
            ],
          ),
          const SizedBox(height: 16),

          // Numpad Grid (Large touch buttons)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    Row(
                      children: [
                        _buildNumKey('7'),
                        const SizedBox(width: 8),
                        _buildNumKey('8'),
                        const SizedBox(width: 8),
                        _buildNumKey('9'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildNumKey('4'),
                        const SizedBox(width: 8),
                        _buildNumKey('5'),
                        const SizedBox(width: 8),
                        _buildNumKey('6'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildNumKey('1'),
                        const SizedBox(width: 8),
                        _buildNumKey('2'),
                        const SizedBox(width: 8),
                        _buildNumKey('3'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildNumKey('0', flex: 2),
                        const SizedBox(width: 8),
                        _buildNumKey('.'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: Column(
                  children: [
                    _buildActionKey(
                      icon: Icons.backspace_outlined,
                      label: 'Sil',
                      color: AppColors.surfaceElevated,
                      onTap: _onBackspace,
                    ),
                    const SizedBox(height: 8),
                    _buildActionKey(
                      icon: Icons.delete_sweep_outlined,
                      label: 'Temizle',
                      color: AppColors.surfaceElevated,
                      onTap: _onClear,
                    ),
                    const SizedBox(height: 8),
                    _buildActionKey(
                      icon: Icons.check_circle,
                      label: 'Onayla',
                      color: AppColors.successGreen,
                      height: 124,
                      onTap: () {
                        if (parsed > 0) {
                          widget.onConfirm(parsed);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetBtn(String label, double val, {bool replace = false}) {
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            if (replace) {
              _input = val.toStringAsFixed(0);
            } else {
              _addQuick(val);
            }
          });
        },
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF243247),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _buildNumKey(String digit, {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: SizedBox(
        height: 58,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF243247),
            foregroundColor: AppColors.textPrimary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: AppColors.border),
            ),
          ),
          onPressed: () => _onKey(digit),
          child: Text(
            digit,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildActionKey({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    double height = 58,
  }) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: AppColors.border),
          ),
          padding: EdgeInsets.zero,
        ),
        onPressed: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
