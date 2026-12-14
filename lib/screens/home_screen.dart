import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models/team_member.dart';
import '../models/user_profile.dart';
import '../services/team_repository.dart';
import 'profile_screen.dart';
import 'service_schedule_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.profile,
    required this.teamId,
    required this.onSignOut,
    super.key,
  });

  final UserProfile profile;
  final String teamId;
  final Future<void> Function() onSignOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repository = TeamRepository();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _membersStream;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _teamsStream;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _membersStream = _repository.watchMembers();
    _teamsStream = _repository.watchTeams();
  }

  Future<void> _changeTeam(String teamId) async {
    try {
      await _repository.changeTeam(widget.profile, teamId);
      if (mounted) {
        _showMessage('Você agora faz parte da equipe $teamId.');
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível mudar de equipe (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  Future<void> _assumeP1(String teamId) async {
    try {
      await _repository.assumeP1(widget.profile.uid, teamId);
      if (mounted) _showMessage('Você assumiu o P1 da equipe $teamId.');
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Não foi possível assumir o P1 (${error.code}).',
          isError: true,
        );
      }
    } on StateError catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _onMenuSelected(String value) async {
    if (value == 'signOut') {
      await widget.onSignOut();
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            ProfileScreen(profile: widget.profile, onSignOut: widget.onSignOut),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wideLayout = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Oitavo Pelotão'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Conta',
            onSelected: _onMenuSelected,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'profile',
                child: ListTile(
                  leading: Icon(Icons.person_outline),
                  title: Text('Meu perfil'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'signOut',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Sair'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: CircleAvatar(
                backgroundColor: const Color(0xFFE6E9E1),
                child: Text(
                  String.fromCharCode(widget.profile.fullName.runes.first)
                      .toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFF1F3A32),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Row(
        children: [
          if (wideLayout) ...[
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
              },
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: Text('Equipes'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people),
                  label: Text('Usuários'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
          ],
          Expanded(child: _buildContent()),
        ],
      ),
      bottomNavigationBar: wideLayout
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Equipes',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people),
                  label: 'Usuários',
                ),
              ],
            ),
    );
  }

  Widget _buildContent() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _membersStream,
      builder: (context, memberSnapshot) {
        if (memberSnapshot.hasError) {
          return _DataProblem(
            message:
                'Não foi possível carregar os usuários: '
                '${memberSnapshot.error}',
          );
        }
        if (memberSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final members = <TeamMember>[];
        try {
          members.addAll(
            memberSnapshot.data!.docs.map(TeamMember.fromDocument),
          );
        } on FormatException catch (error) {
          return _DataProblem(message: error.message.toString());
        } on TypeError {
          return const _DataProblem(
            message: 'Os dados públicos de um usuário estão inválidos.',
          );
        }
        members.sort((a, b) => a.fullName.compareTo(b.fullName));

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _teamsStream,
          builder: (context, teamSnapshot) {
            if (teamSnapshot.hasError) {
              return _DataProblem(
                message:
                    'Não foi possível carregar os líderes: '
                    '${teamSnapshot.error}',
              );
            }
            if (teamSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final leaders = <String, String>{};
            for (final document in teamSnapshot.data!.docs) {
              final leaderUid = document.data()['leaderUid'];
              if (leaderUid is String) {
                leaders[document.id] = leaderUid;
              }
            }

            if (_selectedIndex == 1) {
              return _UsersPage(members: members);
            }
            return _TeamsPage(
              members: members,
              leaders: leaders,
              currentUserId: widget.profile.uid,
              currentTeamId: widget.teamId,
              onChangeTeam: _changeTeam,
              onAssumeP1: _assumeP1,
            );
          },
        );
      },
    );
  }
}

class _TeamsPage extends StatelessWidget {
  const _TeamsPage({
    required this.members,
    required this.leaders,
    required this.currentUserId,
    required this.currentTeamId,
    required this.onChangeTeam,
    required this.onAssumeP1,
  });

  final List<TeamMember> members;
  final Map<String, String> leaders;
  final String currentUserId;
  final String currentTeamId;
  final ValueChanged<String> onChangeTeam;
  final ValueChanged<String> onAssumeP1;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth >= 1000
            ? (constraints.maxWidth - 48) / 3
            : constraints.maxWidth >= 640
            ? (constraints.maxWidth - 24) / 2
            : constraints.maxWidth;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Equipes - Escala de Serviço',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: const Color(0xFF1F3A32),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sua equipe atual: $currentTeamId',
                    style: const TextStyle(color: Color(0xFF626A64)),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 24,
                    runSpacing: 24,
                    children: [
                      for (final team in serviceTeamNames)
                        SizedBox(
                          width: cardWidth,
                          child: _TeamCard(
                            teamId: team,
                            members: members
                                .where((member) => member.teamId == team)
                                .toList(),
                            leaderUid: leaders[team],
                            currentUserId: currentUserId,
                            isCurrentTeam: currentTeamId == team,
                            onChangeTeam: () => onChangeTeam(team),
                            onAssumeP1: () => onAssumeP1(team),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.teamId,
    required this.members,
    required this.leaderUid,
    required this.currentUserId,
    required this.isCurrentTeam,
    required this.onChangeTeam,
    required this.onAssumeP1,
  });

  final String teamId;
  final List<TeamMember> members;
  final String? leaderUid;
  final String currentUserId;
  final bool isCurrentTeam;
  final VoidCallback onChangeTeam;
  final VoidCallback onAssumeP1;

  @override
  Widget build(BuildContext context) {
    TeamMember? leader;
    for (final member in members) {
      if (member.uid == leaderUid) {
        leader = member;
        break;
      }
    }

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isCurrentTeam
              ? const Color(0xFF1F3A32)
              : const Color(0xFFE6E5DE),
          width: isCurrentTeam ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    teamId,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: const Color(0xFF1F3A32),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isCurrentTeam)
                  const Chip(
                    label: Text('Sua equipe'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${members.length} ${members.length == 1 ? 'integrante' : 'integrantes'}',
              style: const TextStyle(color: Color(0xFF777D78)),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F3EE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.military_tech_outlined,
                    color: Color(0xFF1F3A32),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      leader == null ? 'P1: Vaga' : 'P1: ${leader.fullName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (members.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Ainda não há integrantes.',
                  style: TextStyle(color: Color(0xFF777D78)),
                ),
              )
            else
              for (final member in members)
                _TeamMemberTile(
                  member: member,
                  isLeader: member.uid == leaderUid,
                ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: isCurrentTeam
                  ? OutlinedButton.icon(
                      onPressed: leaderUid == currentUserId ? null : onAssumeP1,
                      icon: const Icon(Icons.military_tech_outlined),
                      label: Text(
                        leaderUid == currentUserId ? 'Você é P1' : 'Assumir P1',
                      ),
                    )
                  : OutlinedButton.icon(
                      onPressed: onChangeTeam,
                      icon: const Icon(Icons.swap_horiz),
                      label: Text(
                        'Trocar para equipe $teamId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
            ),
            if (isCurrentTeam) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (context) => ServiceScheduleScreen(
                          teamId: teamId,
                          currentUserId: currentUserId,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.schedule),
                  label: const Text('Escala de serviço'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TeamMemberTile extends StatelessWidget {
  const _TeamMemberTile({required this.member, required this.isLeader});

  final TeamMember member;
  final bool isLeader;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 17,
        backgroundColor: const Color(0xFFE6E9E1),
        child: Text(
          String.fromCharCode(member.fullName.runes.first).toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF1F3A32),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        member.fullName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(member.qra, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: isLeader
          ? const Chip(
              label: Text('P1'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            )
          : null,
    );
  }
}

class _UsersPage extends StatelessWidget {
  const _UsersPage({required this.members});

  final List<TeamMember> members;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Usuários',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: const Color(0xFF1F3A32),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${members.length} ${members.length == 1 ? 'integrante cadastrado' : 'integrantes cadastrados'}',
                    style: const TextStyle(color: Color(0xFF626A64)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: members.isEmpty
                  ? const Center(
                      child: Text('Ainda não há usuários cadastrados.'),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                      itemCount: members.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final member = members[index];
                        return Card(
                          elevation: 0,
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xFFE6E5DE)),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFFE6E9E1),
                              child: Text(
                                String.fromCharCode(member.fullName.runes.first)
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: Color(0xFF1F3A32),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            title: Text(member.fullName),
                            subtitle: Text(member.qra),
                            trailing: Chip(
                              label: Text(member.teamId),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DataProblem extends StatelessWidget {
  const _DataProblem({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
