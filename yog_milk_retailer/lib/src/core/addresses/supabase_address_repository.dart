import 'package:supabase_flutter/supabase_flutter.dart';
import '../mock_engine/contracts/address_repository.dart';

/// Live Supabase repository for `public.retailer_addresses`.
/// Enforces ownership via `retailer_addresses_own_all` RLS and explicit `retailer_id` filters,
/// and switches default addresses atomically via `set_default_retailer_address`.
class SupabaseAddressRepository {
  SupabaseAddressRepository(this._client);

  final SupabaseClient _client;

  Future<List<DeliveryAddressEntity>> getAddresses(String retailerId) async {
    final rows = await _client
        .from('retailer_addresses')
        .select(
          'id, title, business_name, street, area, city, pincode, '
          'drop_instructions, contact_person, contact_phone, is_default',
        )
        .eq('retailer_id', retailerId)
        .order('is_default', ascending: false)
        .order('created_at', ascending: true) as List<dynamic>;

    return rows.map((r) => _mapRow(r as Map<String, dynamic>)).toList();
  }

  Future<DeliveryAddressEntity> addAddress(
    String retailerId,
    DeliveryAddressEntity address,
  ) async {
    if (address.isDefault) {
      await _client
          .from('retailer_addresses')
          .update({'is_default': false})
          .eq('retailer_id', retailerId)
          .eq('is_default', true);
    }

    final inserted = await _client
        .from('retailer_addresses')
        .insert({
          'retailer_id': retailerId,
          'title': address.title.trim(),
          'business_name': address.businessName.trim(),
          'street': address.street.trim(),
          'area': address.area.trim(),
          'city': address.city.trim(),
          'pincode': address.pincode.trim(),
          'drop_instructions': address.dropInstructions.trim(),
          'contact_person': address.contactPerson.trim(),
          'contact_phone': address.contactPhone.trim(),
          'is_default': address.isDefault,
        })
        .select()
        .single();

    return _mapRow(inserted);
  }

  Future<DeliveryAddressEntity> updateAddress(
    String retailerId,
    DeliveryAddressEntity updated,
  ) async {
    if (updated.isDefault) {
      await _client
          .from('retailer_addresses')
          .update({'is_default': false})
          .eq('retailer_id', retailerId)
          .eq('is_default', true)
          .neq('id', updated.id);
    }

    final row = await _client
        .from('retailer_addresses')
        .update({
          'title': updated.title.trim(),
          'business_name': updated.businessName.trim(),
          'street': updated.street.trim(),
          'area': updated.area.trim(),
          'city': updated.city.trim(),
          'pincode': updated.pincode.trim(),
          'drop_instructions': updated.dropInstructions.trim(),
          'contact_person': updated.contactPerson.trim(),
          'contact_phone': updated.contactPhone.trim(),
          'is_default': updated.isDefault,
        })
        .eq('id', updated.id)
        .eq('retailer_id', retailerId)
        .select()
        .single();

    return _mapRow(row);
  }

  Future<void> setDefault(String retailerId, String addressId) async {
    try {
      final result = await _client.rpc(
        'set_default_retailer_address',
        params: {'p_address_id': addressId},
      );
      if (result is Map && result['success'] != true) {
        throw StateError('Failed to update default delivery address.');
      }
    } on PostgrestException catch (error) {
      throw StateError(
        error.message.isNotEmpty
            ? error.message
            : 'Unable to update default delivery address.',
      );
    }
  }

  Future<void> deleteAddress(String retailerId, String addressId) async {
    await _client
        .from('retailer_addresses')
        .delete()
        .eq('id', addressId)
        .eq('retailer_id', retailerId);
  }

  static DeliveryAddressEntity _mapRow(Map<String, dynamic> row) {
    return DeliveryAddressEntity(
      id: row['id'] as String,
      title: (row['title'] as String?) ?? 'Delivery Point',
      businessName: (row['business_name'] as String?) ?? '',
      street: (row['street'] as String?) ?? '',
      area: (row['area'] as String?) ?? '',
      city: (row['city'] as String?) ?? '',
      pincode: (row['pincode'] as String?) ?? '',
      dropInstructions: (row['drop_instructions'] as String?) ?? '',
      contactPerson: (row['contact_person'] as String?) ?? '',
      contactPhone: (row['contact_phone'] as String?) ?? '',
      isDefault: (row['is_default'] as bool?) ?? false,
    );
  }
}
