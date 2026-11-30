import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/utils/money_format.dart';
import '../../data/models/enums.dart';
import '../../data/providers.dart';
class CardReaderHomePage extends ConsumerWidget {
  const CardReaderHomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(cardTotalProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('کارت‌خوان')),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'مجموع کیش‌اوت',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      total.when(
                        data: (value) => Text(
                          formatMoney(value, Currency.afn),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        loading: () => const CircularProgressIndicator(),
                        error: (_, _) => const Text('خطا'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 65,
                child: ElevatedButton(
                  onPressed: () => context.push('/cardreader/group/1'),
                  child: const Text(
                    'ثبت جدید اول',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 65,
                child: ElevatedButton(
                  onPressed: () => context.push('/cardreader/group/2'),
                  child: const Text(
                    'ثبت جدید دوم',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
