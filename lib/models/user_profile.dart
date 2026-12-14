import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.birthDate,
    required this.qra,
    required this.email,
    this.cpf = '',
    this.phone = '',
    this.bloodFactor = '',
  });

  static const bloodFactors = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  final String uid;
  final String fullName;
  final String cpf;
  final String phone;
  final String bloodFactor;
  final DateTime birthDate;
  final String qra;
  final String email;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    final birthDate = data['birthDate'];
    if (birthDate is! Timestamp) {
      throw const FormatException('data de nascimento ausente');
    }

    return UserProfile(
      uid: uid,
      fullName: data['fullName'] as String,
      birthDate: birthDate.toDate(),
      qra: data['qra'] as String,
      email: data['email'] as String,
      cpf: data['cpf'] is String ? data['cpf'] as String : '',
      phone: data['phone'] is String ? data['phone'] as String : '',
      bloodFactor: data['bloodFactor'] is String
          ? data['bloodFactor'] as String
          : '',
    );
  }

  Map<String, dynamic> toMap() {
    final data = <String, dynamic>{
      'fullName': fullName,
      'phone': phone,
      'birthDate': Timestamp.fromDate(birthDate),
      'qra': qra,
      'email': email,
    };
    if (cpf.isNotEmpty) data['cpf'] = cpf;
    if (bloodFactor.isNotEmpty) data['bloodFactor'] = bloodFactor;
    return data;
  }
}

String digitsOnly(String? value) =>
    (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');

bool isValidCpf(String? value) {
  final cpf = digitsOnly(value);
  if (cpf.length != 11 || RegExp(r'^(\d)\1{10}$').hasMatch(cpf)) {
    return false;
  }

  int calculateDigit(String digits, int weight) {
    var sum = 0;
    for (var index = 0; index < digits.length; index++) {
      sum += int.parse(digits[index]) * (weight - index);
    }
    final remainder = (sum * 10) % 11;
    return remainder == 10 ? 0 : remainder;
  }

  final firstDigit = calculateDigit(cpf.substring(0, 9), 10);
  if (firstDigit != int.parse(cpf[9])) {
    return false;
  }

  final secondDigit = calculateDigit(cpf.substring(0, 10), 11);
  return secondDigit == int.parse(cpf[10]);
}

String formatCpf(String value) {
  final normalized = digitsOnly(value);
  final digits = normalized.substring(
    0,
    normalized.length > 11 ? 11 : normalized.length,
  );
  if (digits.length > 9) {
    return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.'
        '${digits.substring(6, 9)}-${digits.substring(9)}';
  }
  if (digits.length > 6) {
    return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.'
        '${digits.substring(6)}';
  }
  if (digits.length > 3) {
    return '${digits.substring(0, 3)}.${digits.substring(3)}';
  }
  return digits;
}

String formatBrazilianPhone(String value) {
  final allDigits = digitsOnly(value);
  final digits = allDigits.substring(
    0,
    allDigits.length > 11 ? 11 : allDigits.length,
  );
  if (digits.length <= 2) {
    return digits;
  }

  final areaCode = digits.substring(0, 2);
  final subscriber = digits.substring(2);
  if (digits.length <= 6) {
    return '($areaCode) $subscriber';
  }
  if (digits.length <= 10) {
    return '($areaCode) ${subscriber.substring(0, 4)}-'
        '${subscriber.substring(4)}';
  }
  return '($areaCode) ${subscriber.substring(0, 5)}-'
      '${subscriber.substring(5)}';
}

String formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

String formatBirthDateInput(String value) {
  final digits = digitsOnly(value);
  final limited = digits.substring(0, digits.length > 8 ? 8 : digits.length);
  if (limited.length > 4) {
    return '${limited.substring(0, 2)}/${limited.substring(2, 4)}/'
        '${limited.substring(4)}';
  }
  if (limited.length > 2) {
    return '${limited.substring(0, 2)}/${limited.substring(2)}';
  }
  return limited;
}

DateTime? parseBirthDate(String value, {DateTime? referenceDate}) {
  final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value.trim());
  if (match == null) return null;

  final day = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final year = int.parse(match[3]!);
  if (year < 1900) return null;

  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  final today = referenceDate ?? DateTime.now();
  final lastAllowedDate = DateTime(today.year, today.month, today.day);
  if (date.isAfter(lastAllowedDate)) return null;
  return date;
}
