import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:nyxproject/core/utils/app_constants.dart';

class OrderApi {
  static String generateIdempotencyKey({
    required int userId,
    String prefix = 'cart-order',
  }) {
    final utcNow = DateTime.now().toUtc();
    final randomPart = utcNow.microsecondsSinceEpoch.toRadixString(36);
    return '$prefix-${utcNow.toIso8601String()}-$userId-$randomPart';
  }

  // Place order
  static Future<Map<String, dynamic>> placeOrder({
    required int userId,
    required String customerName,
    required String phone,
    required String email,
    required String deliveryAddress,
    required String remark,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
    required double tax,
    required double deliveryFee,
    Uint8List? transactionImageBytes,
    String? transactionImageName,
    String? transactionNumber,
    String? token,
    String? idempotencyKey,
    double? totalAmount,
  }) async {
    final Uri uri = Uri.parse("${Constant.apiUrl}/cart/order");

    final request = http.MultipartRequest('POST', uri);

    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.headers['Accept'] = 'application/json';
    request.headers['Idempotency-Key'] =
        (idempotencyKey != null && idempotencyKey.isNotEmpty)
        ? idempotencyKey
        : generateIdempotencyKey(userId: userId);

    request.fields['user_id'] = userId.toString();
    request.fields['customer_name'] = customerName;
    request.fields['phone'] = phone;
    request.fields['email'] = email;
    request.fields['delivery_address'] = deliveryAddress;
    request.fields['remark'] = remark;
    request.fields['payment_method'] = paymentMethod;
    request.fields['items'] = jsonEncode(items);
    request.fields['tax'] = tax.toString();
    request.fields['delivery_fee'] = deliveryFee.toString();
    if (totalAmount != null) {
      request.fields['total_amount'] = totalAmount.toString();
    }

    if (transactionNumber != null && transactionNumber.isNotEmpty) {
      request.fields['transaction_number'] = transactionNumber;
    }

    if (transactionImageBytes != null) {
      request.fields['has_slip'] = 'true';
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          transactionImageBytes,
          filename: transactionImageName ?? 'transaction-slip',
        ),
      );
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return {
        'success': true,
        'data': jsonDecode(response.body),
        'message': 'Order placed successfully',
      };
    } else {
      return {'success': false, 'message': 'Failed to place order'};
    }
  }

  static Future<Map<String, dynamic>> fetchOrders({
    required int userId,
    String? status,
    String? token,
  }) async {
    //  Use the correct endpoint from Postman
    final Uri uri = Uri.parse(
      "${Constant.apiUrl}/cart/orderlist?user_id=$userId",
    );

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    try {
      final response = await http.get(uri, headers: headers);

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        //  Check if response has success and data fields
        if (responseData['success'] == true) {
          return {
            'success': true,
            'data': responseData['data'] ?? [], // The orders list
            'message': responseData['message'] ?? 'Orders fetched successfully',
          };
        } else {
          return {
            'success': false,
            'message': responseData['message'] ?? 'Failed to fetch orders',
          };
        }
      } else if (response.statusCode == 401) {
        return {
          'success': false,
          'message': 'Session expired. Please login again.',
        };
      } else {
        return {
          'success': false,
          'message': 'Server error: ${response.statusCode}',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Network error: $e'};
    }
  }
}
