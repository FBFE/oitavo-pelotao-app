import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../services/profile_repository.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _repository = ProfileRepository();
  bool _isEditing = false;

  Future<void> _editEditableData() async {
    final nameController = TextEditingController(text: widget.profile.fullName);
    final phoneController = TextEditingController(
      text: widget.profile.phone.isEmpty
          ? ''
          : widget.profile.phone.startsWith('+55')
          ? widget.profile.phone.substring(3)
          : widget.profile.phone,
    );
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Editar dados'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (value) {
                    final uppercase = value.toUpperCase();
                    if (uppercase != value) {
                      nameController.value = nameController.value.copyWith(
                        text: uppercase,
                        selection: TextSelection.collapsed(
                          offset: uppercase.length,
                        ),
                      );
                    }
                  },
                  decoration: const InputDecoration(labelText: 'Nome completo'),
                  validator: (value) => value == null || value.trim().length < 3
                      ? 'Informe seu nome completo.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      final digits = digitsOnly(newValue.text);
                      final limited = digits.length > 11
                          ? digits.substring(0, 11)
                          : digits;
                      final formatted = formatBrazilianPhone(limited);
                      return TextEditingValue(
                        text: formatted,
                        selection: TextSelection.collapsed(
                          offset: formatted.length,
                        ),
                      );
                    }),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Contato',
                    prefixText: '+55 ',
                  ),
                  validator: (value) {
                    final length = digitsOnly(value).length;
                    return length == 10 || length == 11
                        ? null
                        : 'Informe um contato com DDD.';
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isEditing = true);
    try {
      await _repository.updateEditableProfile(
        profile: widget.profile,
        fullName: nameController.text,
        phone: phoneController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dados atualizados com sucesso.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseException
          ? 'Não foi possível atualizar os dados (${error.code}).'
          : 'Não foi possível atualizar os dados.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
      if (mounted) setState(() => _isEditing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu perfil'),
        actions: [
          TextButton.icon(
            onPressed: widget.onSignOut,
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
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: const BorderSide(color: Color(0xFFE6E5DE)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: const Color(0xFFE6E9E1),
                            child: Text(
                              String.fromCharCode(
                                widget.profile.fullName.runes.first,
                              ).toUpperCase(),
                              style: const TextStyle(
                                color: Color(0xFF1F3A32),
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.profile.fullName,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.profile.qra,
                                  style: const TextStyle(
                                    color: Color(0xFF626A64),
                                  ),
                                ),
                                IconButton(
                                  onPressed: _isEditing
                                      ? null
                                      : _editEditableData,
                                  tooltip: 'Editar nome e contato',
                                  icon: _isEditing
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.edit_outlined),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      const Divider(),
                      const SizedBox(height: 20),
                      Text(
                        'Dados do cadastro',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth >= 620
                              ? (constraints.maxWidth - 16) / 2
                              : constraints.maxWidth;
                          return Wrap(
                            spacing: 16,
                            runSpacing: 18,
                            children: [
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'E-mail',
                                  value: widget.profile.email,
                                  icon: Icons.email_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'Telefone',
                                  value: widget.profile.phone.isEmpty
                                      ? 'Não informado'
                                      : '+55 ${formatBrazilianPhone(widget.profile.phone.startsWith('+55') ? widget.profile.phone.substring(3) : widget.profile.phone)}',
                                  icon: Icons.phone_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'Data de nascimento',
                                  value: formatDate(widget.profile.birthDate),
                                  icon: Icons.calendar_today_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'QRA',
                                  value: widget.profile.qra,
                                  icon: Icons.military_tech_outlined,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Seus dados são exibidos somente na sua conta.',
                        style: TextStyle(
                          color: Color(0xFF777D78),
                          fontSize: 12,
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
    );
  }
}

class _ProfileInfo extends StatelessWidget {
  const _ProfileInfo({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: const Color(0xFF1F3A32)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Color(0xFF777D78), fontSize: 12),
              ),
              const SizedBox(height: 4),
              SelectableText(
                value,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
