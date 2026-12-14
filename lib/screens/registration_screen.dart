import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/team_member.dart';
import '../models/user_profile.dart';
import '../services/profile_repository.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({required this.user, super.key});

  final User user;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _cpfController = TextEditingController();
  final _phoneController = TextEditingController();
  final _birthDateController = TextEditingController();
  final _qraController = TextEditingController();
  final _repository = ProfileRepository();

  DateTime? _birthDate;
  String? _bloodFactor;
  String? _teamId;
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.user.displayName ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cpfController.dispose();
    _phoneController.dispose();
    _birthDateController.dispose();
    _qraController.dispose();
    super.dispose();
  }

  Future<void> _selectBirthDate() async {
    final today = DateTime.now();
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(today.year - 25),
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Selecione sua data de nascimento',
    );
    if (selectedDate == null || !mounted) return;

    setState(() {
      _birthDate = selectedDate;
      _birthDateController.text = formatDate(selectedDate);
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate() || _birthDate == null) {
      if (_birthDate == null) {
        setState(() => _errorMessage = 'Informe sua data de nascimento.');
      }
      return;
    }

    final cpf = digitsOnly(_cpfController.text);
    final phone = digitsOnly(_phoneController.text);
    final qraRemainder = _qraController.text.trim();
    final email = widget.user.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _errorMessage = 'A conta Google não forneceu um endereço de e-mail.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await _repository.createProfile(
        UserProfile(
          uid: widget.user.uid,
          fullName: _nameController.text.trim(),
          cpf: cpf,
          phone: '+55$phone',
          bloodFactor: _bloodFactor!,
          birthDate: _birthDate!,
          qra: 'AL SD PM $qraRemainder',
          email: email,
        ),
        _teamId!,
      );
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.code == 'permission-denied'
            ? 'O CPF pode já estar vinculado a outro cadastro, ou as regras '
                  'do Firestore ainda não foram configuradas.'
            : 'Não foi possível salvar o cadastro (${error.code}).';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Criar perfil'),
        actions: [
          TextButton.icon(
            onPressed: FirebaseAuth.instance.signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Sair'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: const BorderSide(color: Color(0xFFE6E5DE)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Complete seu cadastro',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: const Color(0xFF1F3A32),
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Precisamos destes dados e da sua equipe para criar seu perfil. '
                          'O e-mail vem da sua conta Google.',
                          style: TextStyle(color: Color(0xFF626A64)),
                        ),
                        const SizedBox(height: 24),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth >= 640
                                ? (constraints.maxWidth - 16) / 2
                                : constraints.maxWidth;
                            return Wrap(
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                SizedBox(width: width, child: _nameField()),
                                SizedBox(width: width, child: _cpfField()),
                                SizedBox(width: width, child: _phoneField()),
                                SizedBox(
                                  width: width,
                                  child: _bloodFactorField(),
                                ),
                                SizedBox(width: width, child: _teamField()),
                                SizedBox(
                                  width: width,
                                  child: _birthDateField(),
                                ),
                                SizedBox(width: width, child: _qraField()),
                                SizedBox(
                                  width: constraints.maxWidth,
                                  child: _emailField(),
                                ),
                              ],
                            );
                          },
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _isSaving ? null : _saveProfile,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check_circle_outline),
                            label: Text(
                              _isSaving ? 'Salvando...' : 'Criar meu perfil',
                            ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nameField() {
    return TextFormField(
      controller: _nameController,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
        labelText: 'Nome completo',
        prefixIcon: Icon(Icons.person_outline),
      ),
      validator: (value) => value == null || value.trim().length < 3
          ? 'Informe seu nome completo.'
          : null,
    );
  }

  Widget _cpfField() {
    return TextFormField(
      controller: _cpfController,
      keyboardType: TextInputType.number,
      inputFormatters: [_maskFormatter(formatCpf, maxLength: 11)],
      decoration: const InputDecoration(
        labelText: 'CPF',
        hintText: '000.000.000-00',
        prefixIcon: Icon(Icons.badge_outlined),
      ),
      validator: (value) => isValidCpf(value) ? null : 'Informe um CPF válido.',
    );
  }

  Widget _phoneField() {
    return TextFormField(
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      inputFormatters: [_maskFormatter(formatBrazilianPhone, maxLength: 11)],
      decoration: const InputDecoration(
        labelText: 'Telefone',
        hintText: '(11) 99999-9999',
        prefixText: '+55 ',
        prefixIcon: Icon(Icons.phone_outlined),
      ),
      validator: (value) {
        final length = digitsOnly(value).length;
        return length == 10 || length == 11
            ? null
            : 'Informe um telefone com DDD.';
      },
    );
  }

  Widget _bloodFactorField() {
    return DropdownButtonFormField<String>(
      initialValue: _bloodFactor,
      decoration: const InputDecoration(
        labelText: 'Fator RH',
        prefixIcon: Icon(Icons.bloodtype_outlined),
      ),
      items: UserProfile.bloodFactors
          .map((factor) => DropdownMenuItem(value: factor, child: Text(factor)))
          .toList(),
      onChanged: (value) => setState(() => _bloodFactor = value),
      validator: (value) => value == null ? 'Selecione seu fator RH.' : null,
    );
  }

  Widget _birthDateField() {
    return TextFormField(
      controller: _birthDateController,
      keyboardType: TextInputType.number,
      inputFormatters: [_maskFormatter(formatBirthDateInput, maxLength: 8)],
      onChanged: (value) => _birthDate = parseBirthDate(value),
      decoration: InputDecoration(
        labelText: 'Data de nascimento',
        hintText: 'DD/MM/AAAA',
        prefixIcon: const Icon(Icons.calendar_today_outlined),
        suffixIcon: IconButton(
          tooltip: 'Selecionar no calendário',
          onPressed: _selectBirthDate,
          icon: const Icon(Icons.edit_calendar_outlined),
        ),
      ),
      validator: (value) => parseBirthDate(value ?? '') == null
          ? 'Informe uma data válida no formato DD/MM/AAAA.'
          : null,
    );
  }

  Widget _teamField() {
    return DropdownButtonFormField<String>(
      initialValue: _teamId,
      decoration: const InputDecoration(
        labelText: 'Equipe',
        prefixIcon: Icon(Icons.groups_outlined),
      ),
      items: serviceTeamNames
          .map((team) => DropdownMenuItem(value: team, child: Text(team)))
          .toList(),
      onChanged: (value) => setState(() => _teamId = value),
      validator: (value) =>
          value == null ? 'Escolha a equipe da qual fará parte.' : null,
    );
  }

  Widget _qraField() {
    return TextFormField(
      controller: _qraController,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
        labelText: 'QRA',
        prefixText: 'AL SD PM ',
        prefixIcon: Icon(Icons.military_tech_outlined),
      ),
      validator: (value) => value == null || value.trim().isEmpty
          ? 'Complete seu QRA após o prefixo.'
          : null,
    );
  }

  Widget _emailField() {
    return TextFormField(
      initialValue: widget.user.email ?? '',
      readOnly: true,
      decoration: const InputDecoration(
        labelText: 'E-mail de acesso',
        prefixIcon: Icon(Icons.email_outlined),
      ),
    );
  }

  TextInputFormatter _maskFormatter(
    String Function(String) format, {
    required int maxLength,
  }) {
    return TextInputFormatter.withFunction((oldValue, newValue) {
      final digits = digitsOnly(newValue.text);
      final limitedDigits = digits.substring(
        0,
        digits.length > maxLength ? maxLength : digits.length,
      );
      final formatted = format(limitedDigits);
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    });
  }
}
