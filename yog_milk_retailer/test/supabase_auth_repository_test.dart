import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yog_milk_retailer/src/core/auth/phone_utils.dart';
import 'package:yog_milk_retailer/src/core/auth/supabase_auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/auth_repository.dart';
import 'package:yog_milk_retailer/src/core/mock_engine/contracts/retailer_repository.dart';

void main() {
  group('PhoneUtils', () {
    test('validates Indian 10-digit mobile numbers starting with 6-9', () {
      expect(PhoneUtils.isValidIndianMobile('9822012345'), isTrue);
      expect(PhoneUtils.isValidIndianMobile('6000000000'), isTrue);
      expect(PhoneUtils.isValidIndianMobile('5123456789'), isFalse);
      expect(PhoneUtils.isValidIndianMobile('98220'), isFalse);
    });

    test('normalizes national numbers to E.164', () {
      expect(
        PhoneUtils.normalizeToE164(
          countryCode: '+91',
          nationalNumber: '98220 12345',
        ),
        equals('+919822012345'),
      );
      expect(
        PhoneUtils.normalizeToE164(
          countryCode: '+91',
          nationalNumber: '09822012345',
        ),
        equals('+919822012345'),
      );
      expect(
        PhoneUtils.normalizeToE164(
          countryCode: '+91',
          nationalNumber: '919822012345',
        ),
        equals('+919822012345'),
      );
    });

    test('masks E.164 numbers cleanly', () {
      expect(PhoneUtils.maskPhone('+919822012345'), equals('+91 XXXXXXX345'));
    });
  });

  group('SupabaseAuthRepository mappers', () {
    test('maps PostgreSQL retailer_approval_status values', () {
      expect(
        SupabaseAuthRepository.parseApprovalStatus('APPROVED'),
        equals(RetailerApprovalStatus.approved),
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('WAITING_APPROVAL'),
        equals(RetailerApprovalStatus.approved),
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('REJECTED'),
        equals(RetailerApprovalStatus.rejected),
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('SUSPENDED'),
        equals(RetailerApprovalStatus.suspended),
      );
      expect(
        SupabaseAuthRepository.parseApprovalStatus('DEACTIVATED'),
        equals(RetailerApprovalStatus.deactivated),
      );
    });

    test('maps AuthException messages to OtpVerificationError', () {
      expect(
        SupabaseAuthRepository.mapAuthExceptionToOtpError(
          const AuthException('Token has expired or is invalid'),
        ),
        equals(OtpVerificationError.expiredOtp),
      );
      expect(
        SupabaseAuthRepository.mapAuthExceptionToOtpError(
          const AuthException('Invalid OTP token'),
        ),
        equals(OtpVerificationError.invalidOtp),
      );
      expect(
        SupabaseAuthRepository.mapAuthExceptionToOtpError(
          const AuthException('Too many requests', statusCode: '429'),
        ),
        equals(OtpVerificationError.tooManyAttempts),
      );
    });

    test('maps Supabase retailers row to RetailerProfileEntity', () {
      final entity = SupabaseAuthRepository.mapRetailerRow({
        'id': '11111111-1111-1111-1111-111111111111',
        'account_code': 'YM-ACC-0999',
        'business_name': 'Shree Ganesh Dairy',
        'owner_name': 'Suresh Kulkarni',
        'phone': '+919822099999',
        'email': 'suresh@ganeshdairy.in',
        'business_type': 'Dairy Parlor',
        'fssai_number': '11524001000123',
        'shop_address': 'Plot 12, Kothrud',
        'city': 'Pune',
        'district': 'Pune',
        'state': 'Maharashtra',
        'pincode': '411038',
        'area': 'Kothrud',
        'delivery_address': 'Plot 12, Kothrud',
        'approval_status': 'WAITING_APPROVAL',
        'has_pending_payment_block': false,
        'hold_reason': null,
      });

      expect(entity.id, equals('11111111-1111-1111-1111-111111111111'));
      expect(entity.accountCode, equals('YM-ACC-0999'));
      expect(entity.isPendingApproval, isFalse);
      expect(entity.isActive, isTrue);
      expect(entity.hasPendingPaymentBlock, isFalse);
    });
  });
}
