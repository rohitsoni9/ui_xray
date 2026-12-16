import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:ui_xray/ui_xray.dart';

void main() {
  runApp(const XrayDemoApp());
}

class XrayDemoApp extends StatelessWidget {
  const XrayDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ui_xray Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF10B981),
        useMaterial3: true,
      ),
      navigatorObservers: <NavigatorObserver>[
        XrayNavigatorObserver(),
      ],
      builder: (BuildContext context, Widget? child) {
        return XrayOverlay(
          child: child ?? const SizedBox.shrink(),
        );
      },
      initialRoute: '/customer',
      routes: <String, WidgetBuilder>{
        '/customer': (BuildContext context) => const CustomerScreen(),
        '/orders': (BuildContext context) => const OrdersScreen(),
      },
    );
  }
}

Dio createDemoDio() {
  final Dio dio = Dio(BaseOptions(baseUrl: 'https://api.acme.dev'));
  dio.httpClientAdapter = _MockApiAdapter();
  dio.interceptors.add(XrayDioInterceptor());
  return dio;
}

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key});

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  final Dio _dio = createDemoDio();
  Map<String, dynamic>? _customer;

  @override
  void initState() {
    super.initState();
    _loadCustomer();
  }

  Future<void> _loadCustomer() async {
    final Response<dynamic> response =
        await _dio.get<dynamic>('/v1/customers/cus_9482');
    if (mounted) {
      setState(() {
        _customer = Map<String, dynamic>.from(
          response.data['data']['customer'] as Map<dynamic, dynamic>,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Profile'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'Orders',
            onPressed: () => Navigator.of(context).pushNamed('/orders'),
          ),
        ],
      ),
      body: _customer == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.verified_user,
                              color: Color(0xFF10B981),
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _customer!['fullName'] as String,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            Chip(
                              label: Text(_customer!['status'] as String),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _customer!['email'] as String,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Lifetime Spend: \$1,249.00',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed('/orders'),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('View Recent Orders'),
                ),
              ],
            ),
    );
  }
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final Dio _dio = createDemoDio();
  List<Map<String, dynamic>> _items = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    final Response<dynamic> response = await _dio.get<dynamic>('/v1/orders');
    if (mounted) {
      final List<dynamic> rawItems =
          response.data['data']['items'] as List<dynamic>;
      setState(() {
        _items = rawItems
            .map((dynamic e) =>
                Map<String, dynamic>.from(e as Map<dynamic, dynamic>))
            .toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recent Orders')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (BuildContext context, int index) {
          final Map<String, dynamic> item = _items[index];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(item['title'] as String),
              subtitle: Text(item['orderNumber'] as String),
              trailing: Text(item['status'] as String),
            ),
          );
        },
      ),
    );
  }
}

class _MockApiAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final Map<String, dynamic> body;
    if (options.path.contains('/customers/')) {
      body = <String, dynamic>{
        'data': <String, dynamic>{
          'customer': <String, dynamic>{
            'id': 'cus_9482',
            'fullName': 'Elena Rostova',
            'email': 'elena.rostova@acme.io',
            'status': 'Active',
            'lifetimeSpend': '1249.00',
          },
        },
      };
    } else {
      body = <String, dynamic>{
        'data': <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'title': 'Pro Annual Plan',
              'orderNumber': 'ORD-2026-8841',
              'status': 'Active',
            },
            <String, dynamic>{
              'title': 'Dedicated Support Add-on',
              'orderNumber': 'ORD-2026-8842',
              'status': 'Fulfilled',
            },
          ],
        },
      };
    }

    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
