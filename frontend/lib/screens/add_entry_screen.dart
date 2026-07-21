import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/finance_api.dart';

enum _EntryMode { manual, scan }

class AddEntryScreen extends StatefulWidget {
  final FinanceApi api;
  const AddEntryScreen({super.key, required this.api});

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  _EntryMode _mode = _EntryMode.manual;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _date = DateTime.now();
  String _paymentMode = 'upi';
  String? _categoryId;
  File? _receiptImage;
  bool _submitting = false;
  bool _scanning = false;

  late Future<List<ExpenseCategory>> _categoriesFuture;

  @override
  void initState() {
    super.initState();
    _categoriesFuture = widget.api.fetchExpenseCategories();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickAndScanImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;

    setState(() {
      _receiptImage = File(picked.path);
      _scanning = true;
    });

    try {
      final result = await widget.api.scanReceipt(_receiptImage!);
      setState(() {
        if (result.amount != null && result.amount! > 0) {
          _amountController.text = result.amount!.toStringAsFixed(0);
        }
        if (result.date != null) _date = result.date!;
        if (result.paymentMode != null) _paymentMode = result.paymentMode!;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not read the receipt: $e')));
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid amount')));
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.api.createExpense(
        categoryId: _categoryId,
        amount: amount,
        expenseDate: _date,
        paymentMode: _paymentMode,
        note: _noteController.text.isEmpty ? null : _noteController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Entry saved')));
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add entry')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<_EntryMode>(
              segments: const [
                ButtonSegment(value: _EntryMode.manual, label: Text('Manual')),
                ButtonSegment(value: _EntryMode.scan, label: Text('Scan receipt')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 20),
            if (_mode == _EntryMode.scan) ...[
              _ReceiptUploadBox(
                image: _receiptImage,
                scanning: _scanning,
                onTap: _pickAndScanImage,
              ),
              const SizedBox(height: 16),
              if (_receiptImage != null && !_scanning)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1F5EE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.check_circle_outline, size: 16, color: Color(0xFF0F6E56)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Details extracted — review before saving',
                          style: TextStyle(fontSize: 12, color: Color(0xFF0F6E56)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: false),
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<ExpenseCategory>>(
              future: _categoriesFuture,
              builder: (context, snapshot) {
                final categories = snapshot.data ?? [];
                return DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Date'),
                      child: Text('${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _paymentMode,
                    decoration: const InputDecoration(labelText: 'Payment mode'),
                    items: const [
                      DropdownMenuItem(value: 'upi', child: Text('UPI')),
                      DropdownMenuItem(value: 'card', child: Text('Card')),
                      DropdownMenuItem(value: 'cash', child: Text('Cash')),
                      DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
                    ],
                    onChanged: (v) => setState(() => _paymentMode = v ?? 'upi'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : _save,
              child: _submitting
                  ? const SizedBox(
                      height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save entry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptUploadBox extends StatelessWidget {
  final File? image;
  final bool scanning;
  final VoidCallback onTap;
  const _ReceiptUploadBox({required this.image, required this.scanning, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: scanning ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFB5B3AA), width: 1.5, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            if (image != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(image!, height: 120, fit: BoxFit.cover),
              )
            else
              const Icon(Icons.photo_outlined, size: 28, color: Colors.grey),
            const SizedBox(height: 10),
            if (scanning)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 14, width: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 8),
                  Text('Reading receipt...', style: TextStyle(fontSize: 13)),
                ],
              )
            else
              Text(
                image == null
                    ? 'Upload a screenshot or photo of the payment'
                    : 'Tap to choose a different image',
                style: const TextStyle(fontSize: 13, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 10),
            if (!scanning)
              OutlinedButton.icon(
                onPressed: onTap,
                icon: const Icon(Icons.upload_outlined, size: 16),
                label: const Text('Choose image'),
              ),
          ],
        ),
      ),
    );
  }
}
