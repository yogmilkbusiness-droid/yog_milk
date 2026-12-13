import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../addresses/supabase_address_repository.dart';
import '../supabase/supabase_config.dart';
import 'auth_controller.dart';
import 'contracts/address_repository.dart';
import 'persistence/mock_storage_service.dart';
import 'seed/mock_addresses.dart';

class AddressNotifier extends StateNotifier<List<DeliveryAddressEntity>> {
  final SupabaseAddressRepository? _liveRepo;
  final String? _retailerId;

  AddressNotifier([this._liveRepo, this._retailerId])
      : super(_liveRepo != null ? const [] : mockInitialAddresses) {
    if (_liveRepo != null && _retailerId != null) {
      Future.microtask(refresh);
    } else {
      _loadSaved();
    }
  }

  bool get isLiveMode => _liveRepo != null;

  Future<void> refresh() async {
    final repo = _liveRepo;
    final rid = _retailerId;
    if (repo == null || rid == null) return;
    try {
      state = await repo.getAddresses(rid);
    } catch (_) {
      // Preserve last fetched addresses on transient error
    }
  }

  Future<void> _loadSaved() async {
    if (_liveRepo != null) return;
    final saved = await MockStorageService.getAddresses();
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  void addAddress(DeliveryAddressEntity address) {
    final repo = _liveRepo;
    final rid = _retailerId;
    if (repo != null && rid != null) {
      Future.microtask(() async {
        await repo.addAddress(rid, address);
        await refresh();
      });
      return;
    }

    if (address.isDefault) {
      state = [
        ...state.map((a) => a.copyWith(isDefault: false)),
        address,
      ];
    } else {
      state = [...state, address];
    }
    MockStorageService.saveAddresses(state);
  }

  void updateAddress(DeliveryAddressEntity updated) {
    final repo = _liveRepo;
    final rid = _retailerId;
    if (repo != null && rid != null) {
      Future.microtask(() async {
        await repo.updateAddress(rid, updated);
        await refresh();
      });
      return;
    }

    state = state.map((a) {
      if (a.id == updated.id) {
        return updated;
      }
      if (updated.isDefault) {
        return a.copyWith(isDefault: false);
      }
      return a;
    }).toList();
    MockStorageService.saveAddresses(state);
  }

  void setDefault(String id) {
    final repo = _liveRepo;
    final rid = _retailerId;
    if (repo != null && rid != null) {
      Future.microtask(() async {
        try {
          await repo.setDefault(rid, id);
        } catch (_) {
          // Keep state synchronized with server even if RPC rejects
        } finally {
          await refresh();
        }
      });
      return;
    }

    state = state.map((a) {
      return a.copyWith(isDefault: a.id == id);
    }).toList();
    MockStorageService.saveAddresses(state);
  }

  void deleteAddress(String id) {
    final repo = _liveRepo;
    final rid = _retailerId;
    if (repo != null && rid != null) {
      Future.microtask(() async {
        await repo.deleteAddress(rid, id);
        await refresh();
      });
      return;
    }

    final list = state.where((a) => a.id != id).toList();
    if (list.isNotEmpty && !list.any((a) => a.isDefault)) {
      list[0] = list[0].copyWith(isDefault: true);
    }
    state = list;
    MockStorageService.saveAddresses(state);
  }

  DeliveryAddressEntity? get defaultAddress {
    try {
      return state.firstWhere((a) => a.isDefault);
    } catch (_) {
      return state.isNotEmpty ? state.first : null;
    }
  }
}

final addressProvider =
    StateNotifierProvider<AddressNotifier, List<DeliveryAddressEntity>>((ref) {
  final client = SupabaseBootstrap.clientOrNull;
  final authState = ref.watch(authControllerProvider);
  final rid = authState.profile?.id;
  if (client != null && authState.isAuthenticated && rid != null) {
    return AddressNotifier(SupabaseAddressRepository(client), rid);
  }
  return AddressNotifier();
});
