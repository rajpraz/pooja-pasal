import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pooja_pasal/app/router/route_names.dart';
import 'package:pooja_pasal/app/theme/app_colors.dart';
import 'package:pooja_pasal/app/theme/app_tokens.dart';
import 'package:pooja_pasal/core/l10n/tr.dart';
import 'package:pooja_pasal/core/widgets/refreshable.dart';
import 'package:pooja_pasal/features/admin/shared/admin_ui.dart';
import 'package:pooja_pasal/features/admin/users/presentation/providers/admin_user_providers.dart';
import 'package:pooja_pasal/features/auth/domain/entities/app_user.dart';
import 'package:pooja_pasal/shared/widgets/empty_view.dart';
import 'package:pooja_pasal/shared/widgets/error_view.dart';
import 'package:pooja_pasal/shared/widgets/loading_view.dart';

/// Read-only user directory. Role changes are never made from this list —
/// see `admin_user_detail_page.dart` for the one gated promote-to-admin
/// action, and `admin_seller_detail_page.dart` for seller demote/restore.
/// No PII beyond what's already on [AppUser] (name/email/phone/role/join
/// date) is fetched or shown.
class AdminUsersPage extends ConsumerStatefulWidget {
  const AdminUsersPage({super.key});

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  String _query = '';

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return AppColors.error;
      case 'seller':
        return AppColors.khaltiPurple;
      default:
        return AppColors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(allUsersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(tr('Users')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: tr('Search by name or email'),
                isDense: true,
              ),
            ),
          ),
        ),
      ),
      body: Refreshable(
          onRefresh: () => ref.refresh(allUsersProvider.future),
          child: usersAsync.when(
            loading: () => const LoadingView(),
            error: (err, st) => ErrorView(
                title: tr('Could not load users'),
                error: err,
                onRetry: () => ref.invalidate(allUsersProvider)),
            data: (users) {
              final filtered = _query.isEmpty
                  ? users
                  : users
                      .where((u) =>
                          u.name.toLowerCase().contains(_query) ||
                          u.email.toLowerCase().contains(_query))
                      .toList();

              if (filtered.isEmpty) {
                return EmptyView(
                  icon: Icons.people_outline,
                  title: tr('No users found'),
                  subtitle: tr('Try a different search.'),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final AppUser user = filtered[index];
                  final name = user.name.isEmpty ? tr('(no name)') : user.name;
                  return AdminCard(
                    onTap: () =>
                        context.push(RouteNames.adminUserDetailPath(user.uid)),
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        InitialAvatar(
                            name: user.name.isEmpty ? user.email : user.name,
                            imageUrl: user.photoUrl),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.text)),
                              const SizedBox(height: AppSpace.xxs),
                              Text(user.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: AppColors.muted,
                                      fontSize: AppText.small)),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        StatusPill(
                            label: trCode(user.role).toUpperCase(),
                            color: _roleColor(user.role)),
                      ],
                    ),
                  );
                },
              );
            },
          )),
    );
  }
}
