import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu perfil'),
        actions: [
          TextButton.icon(
            onPressed: onSignOut,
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
                              String.fromCharCode(profile.fullName.runes.first)
                                  .toUpperCase(),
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
                                  profile.fullName,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  profile.qra,
                                  style: const TextStyle(
                                    color: Color(0xFF626A64),
                                  ),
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
                                  value: profile.email,
                                  icon: Icons.email_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'CPF',
                                  value: formatCpf(profile.cpf),
                                  icon: Icons.badge_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'Telefone',
                                  value:
                                      '+55 ${formatBrazilianPhone(profile.phone.substring(3))}',
                                  icon: Icons.phone_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'Fator RH',
                                  value: profile.bloodFactor,
                                  icon: Icons.bloodtype_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'Data de nascimento',
                                  value: formatDate(profile.birthDate),
                                  icon: Icons.calendar_today_outlined,
                                ),
                              ),
                              SizedBox(
                                width: width,
                                child: _ProfileInfo(
                                  label: 'QRA',
                                  value: profile.qra,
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
