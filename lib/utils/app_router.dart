import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../providers/auth_provider.dart';
import '../screens/announcements/announcements_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/caretakers/add_caretaker_screen.dart';
import '../screens/caretakers/caretakers_screen.dart';
import '../screens/details/details_screen.dart';
import '../screens/details/old_documents_screen.dart';
import '../screens/details/person_detail_screen.dart';
import '../screens/documents/documents_screen.dart';
import '../screens/home/dashboard_screen.dart';
import '../screens/maintenance/maintenance_screen.dart';
import '../screens/payments/payments_screen.dart';
import '../screens/payments/rent_receipt_screen.dart';
import '../screens/payments/tenant_receipts_screen.dart';
import '../screens/profile/edit_profile_screen.dart';
import '../screens/profile/help_support_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/profile/security_screen.dart';
import '../screens/properties/add_property_screen.dart';
import '../screens/properties/properties_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/tenants/add_tenant_screen.dart';
import '../screens/tenants/tenants_screen.dart';

class AppRouter {
  static GoRouter getRouter(AuthProvider auth) {
    return GoRouter(
      initialLocation: '/login',
      refreshListenable: auth,
      redirect: (BuildContext context, GoRouterState state) {
        final loc = state.matchedLocation;
        final loggedIn = auth.isAuthenticated;
        final authRoute = loc == '/login' || loc == '/register';

        if (!loggedIn && !authRoute) {
          return '/login';
        }
        if (loggedIn && authRoute) {
          return '/dashboard';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/dashboard',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/properties',
          builder: (context, state) => const PropertiesScreen(),
        ),
        GoRoute(
          path: '/properties/add',
          builder: (context, state) => const AddPropertyScreen(),
        ),
        GoRoute(
          path: '/tenants',
          builder: (context, state) => const TenantsScreen(),
        ),
        GoRoute(
          path: '/tenants/add',
          builder: (context, state) => const AddTenantScreen(),
        ),
        GoRoute(
          path: '/caretakers',
          builder: (context, state) => const CaretakersScreen(),
        ),
        GoRoute(
          path: '/caretakers/add',
          builder: (context, state) => const AddCaretakerScreen(),
        ),
        GoRoute(
          path: '/details',
          builder: (context, state) => const DetailsScreen(),
        ),
        GoRoute(
          path: '/old-documents',
          builder: (context, state) => const OldDocumentsScreen(),
        ),
        GoRoute(
          path: '/details/person/caretaker/:id',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return PersonDetailScreen(type: 'caretaker', id: id);
          },
        ),
        GoRoute(
          path: '/details/person/tenant/:id',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return PersonDetailScreen(type: 'tenant', id: id);
          },
        ),
        GoRoute(
          path: '/payments',
          builder: (context, state) => const PaymentsScreen(),
        ),
        GoRoute(
          path: '/reports',
          builder: (context, state) => const ReportsScreen(),
        ),
        GoRoute(
          path: '/receipts',
          builder: (context, state) => const TenantReceiptsScreen(),
        ),
        GoRoute(
          path: '/payments/receipt/:paymentId',
          builder: (context, state) {
            final paymentId = state.pathParameters['paymentId']!;
            return RentReceiptScreen(paymentId: paymentId);
          },
        ),
        GoRoute(
          path: '/payments/callback',
          builder: (context, state) => const PaymentsScreen(),
        ),
        GoRoute(
          path: '/maintenance',
          builder: (context, state) => const MaintenanceScreen(),
        ),
        GoRoute(
          path: '/announcements',
          builder: (context, state) => const AnnouncementsScreen(),
        ),
        GoRoute(
          path: '/documents',
          builder: (context, state) => const DocumentsScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: '/profile/edit',
          builder: (context, state) => const EditProfileScreen(),
        ),
        GoRoute(
          path: '/profile/security',
          builder: (context, state) => const SecurityScreen(),
        ),
        GoRoute(
          path: '/profile/help',
          builder: (context, state) => const HelpSupportScreen(),
        ),
      ],
    );
  }
}
