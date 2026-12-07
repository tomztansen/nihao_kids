import 'package:flutter/material.dart';
import '../services/reward_service.dart';
import '../theme/app_theme.dart';

/// Modal Toko Khusus Orang Tua (Google Play In-App Purchase)
class ParentStoreDialog extends StatefulWidget {
  final VoidCallback onPurchaseCompleted;

  const ParentStoreDialog({Key? key, required this.onPurchaseCompleted}) : super(key: key);

  static Future<void> show(BuildContext context, {required VoidCallback onPurchaseCompleted}) {
    return showDialog(
      context: context,
      builder: (_) => ParentStoreDialog(onPurchaseCompleted: onPurchaseCompleted),
    );
  }

  @override
  State<ParentStoreDialog> createState() => _ParentStoreDialogState();
}

class _ParentStoreDialogState extends State<ParentStoreDialog> {
  static const bool isPaymentReady = false;

  bool _loading = false;

  void _buyPremium() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 600)); // Simulasi koneksi Play Billing
    await RewardService().purchasePremium();
    setState(() => _loading = false);

    if (mounted) {
      widget.onPurchaseCompleted();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.secondaryGreen,
          content: Text('🎉 Selamat! Paket Bao Bao Premium berhasil diaktifkan selamanya!'),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  void _buyBambooPack(int amount, String price) async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 500));
    await RewardService().purchaseBambooPack(amount);
    setState(() => _loading = false);

    if (mounted) {
      widget.onPurchaseCompleted();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.secondaryGreen,
          content: Text('🎋 Berhasil membeli +$amount Bambu ($price)!'),
        ),
      );
    }
  }

  void _restorePurchases() async {
    setState(() => _loading = true);
    final restored = await RewardService().restorePurchases();
    setState(() => _loading = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: restored ? AppColors.secondaryGreen : Colors.blueGrey,
          content: Text(restored
              ? '✅ Pembelian Bao Bao Premium berhasil dipulihkan!'
              : 'Tidak ditemukan riwayat pembelian sebelumnya pada akun ini.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPrem = RewardService().isPremium;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Pojok orang tua',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!isPaymentReady)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Pembelian segera tersedia.',
                    style: TextStyle(color: AppColors.mutedInk)),
                ),

              // Hero Card: Bao Bao Premium
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.paperLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Bao Bao Premium',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '• Hapus semua iklan selamanya\n• Bonus langsung +100 Bambu 🎋\n• Kostum Eksklusif: Mahkota Kaisar Emas 👑\n• Bonus +20% XP Belajar & Lencana Emas',
                      style: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF4E342E)),
                    ),
                    const SizedBox(height: 12),
                    if (isPrem)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryGreen,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          '✅ Paket Premium Telah Aktif',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      )
                    else if (isPaymentReady)
                      ElevatedButton(
                        onPressed: _loading ? null : _buyPremium,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFA03718),
                          foregroundColor: Colors.white,
                          elevation: 3,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 4,
                          children: [
                            Text('Rp49.000', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                            Text(
                              '(Hemat Rp30.000)',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFFFFE9E1),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Text('Rp49.000',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Section Top Up Bambu
              const Row(
                children: [
                  Text('🎋', style: TextStyle(fontSize: 20)),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Paket Top Up Bambu Panda',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 4 Paket Top Up
              _buildTopUpTile('Mini: 100 Bambu', 'Rp10.000', '100/bambu', 100),
              const SizedBox(height: 8),
              _buildTopUpTile('Small: 250 Bambu', 'Rp20.000', '80/bambu', 250),
              const SizedBox(height: 8),
              _buildTopUpTile('Large: 600 Bambu (Populer)', 'Rp45.000', '75/bambu', 600),
              const SizedBox(height: 8),
              _buildTopUpTile('Mega: 1.500 Bambu (Paling Hemat)', 'Rp99.000', '66/bambu', 1500),

              const SizedBox(height: 14),

              if (isPaymentReady)
                TextButton.icon(
                  onPressed: _loading ? null : _restorePurchases,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Pulihkan pembelian'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopUpTile(String name, String price, String rate, int amount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          if (isPaymentReady) ...[
            Text('Rp$rate', style: const TextStyle(color: AppColors.mutedInk, fontSize: 12)),
            TextButton(
              onPressed: _loading ? null : () => _buyBambooPack(amount, price),
              style: TextButton.styleFrom(foregroundColor: AppColors.secondaryGreen),
              child: Text(price),
            ),
          ] else
            Text(price,
              style: const TextStyle(color: AppColors.mutedInk, fontSize: 13)),
        ],
      ),
    );
  }
}
