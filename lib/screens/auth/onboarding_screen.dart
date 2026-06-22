import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';

class OnboardingScreen extends StatefulWidget {
  final String? from;
  const OnboardingScreen({super.key, this.from});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _initialized = false;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  final _areaController = TextEditingController();
  final _houseNoController = TextEditingController();

  String? _nameError;
  String? _phoneError;
  String? _areaError;
  String? _houseNoError;

  bool _isLocating = false;
  bool _isSubmitting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      
      // Pre-fill name and phone if available
      _nameController = TextEditingController(text: user?['name'] ?? '');
      _phoneController = TextEditingController(
        text: (user?['phone'] != null && user?['phone'] != 'Not Provided')
            ? user!['phone']
            : '',
      );
      
      // Pre-fill address details if they exist and aren't default "Not Provided"
      final address = user?['address'];
      if (address != null && address != 'Not Provided' && address.toString().contains(',')) {
        final parts = address.toString().split(',');
        if (parts.length >= 2) {
          _houseNoController.text = parts[0].trim();
          _areaController.text = parts.sublist(1).join(',').trim();
        } else {
          _areaController.text = address.toString();
        }
      }
      
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _areaController.dispose();
    _houseNoController.dispose();
    super.dispose();
  }

  // Simulated Auto-Locate
  Future<void> _handleAutoLocate() async {
    setState(() {
      _isLocating = true;
    });

    // Simulate GPS locate & reverse geocoding delay
    await Future.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    setState(() {
      _areaController.text = 'Uttara, Dhaka';
      _houseNoController.text = 'Sector 4, Road 12, House 15';
      _isLocating = false;
      _areaError = null;
      _houseNoError = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.gps_fixed, color: Colors.white),
            SizedBox(width: 8),
            Text('Location auto-detected successfully!'),
          ],
        ),
        backgroundColor: Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  bool _validate() {
    bool isValid = true;
    setState(() {
      _nameError = null;
      _phoneError = null;
      _areaError = null;
      _houseNoError = null;
    });

    if (_nameController.text.trim().isEmpty) {
      setState(() => _nameError = 'Full name is required.');
      isValid = false;
    }

    final phone = _phoneController.text.trim();
    final phoneRegex = RegExp(r'^[0-9]{10,11}$');
    if (phone.isEmpty) {
      setState(() => _phoneError = 'Mobile number is required.');
      isValid = false;
    } else if (!phoneRegex.hasMatch(phone)) {
      setState(() => _phoneError = 'Enter a valid 10 or 11 digit number.');
      isValid = false;
    }

    if (_areaController.text.trim().isEmpty) {
      setState(() => _areaError = 'City / Area is required.');
      isValid = false;
    }

    if (_houseNoController.text.trim().isEmpty) {
      setState(() => _houseNoError = 'House & street info is required.');
      isValid = false;
    }

    return isValid;
  }

  Future<void> _handleSubmit() async {
    if (!_validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final combinedAddress = '${_houseNoController.text.trim()}, ${_areaController.text.trim()}';

    final success = await authProvider.updateProfile(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      address: combinedAddress,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Account setup complete! Welcome to PrettyFresh.'),
          backgroundColor: Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.go(widget.from ?? '/');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to save profile. Please try again.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF8FAF7), Color(0xFFE8F5E9)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                // Header Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                  decoration: const BoxDecoration(
                    color: Color(0xFF2E7D32),
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Header Icon (Check Circle Glow)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(40),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_outline,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Welcome to PrettyFresh!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Let's finish setting up your account so we can deliver fresh groceries right to your door.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withAlpha(220),
                          height: 1.4,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      // Section 1: Personal Details Card
                      _buildSectionCard(
                        title: 'Personal Details',
                        icon: Icons.person_outline,
                        children: [
                          // Full Name Field
                          TextField(
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: 'Full Name',
                              errorText: _nameError,
                              prefixIcon: const Icon(Icons.person, color: Color(0xFF2E7D32)),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFFE2E8E1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Mobile Number Field
                          TextField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: 'Mobile Number',
                              errorText: _phoneError,
                              prefixIcon: const Icon(Icons.phone_android, color: Color(0xFF2E7D32)),
                              helperText: 'Enter 10 or 11 digit number (e.g. 01700000000)',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFFE2E8E1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 20),

                      // Section 2: Delivery Address Card
                      _buildSectionCard(
                        title: 'Delivery Address',
                        icon: Icons.map_outlined,
                        trailing: TextButton.icon(
                          onPressed: _isLocating ? null : _handleAutoLocate,
                          icon: _isLocating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF2E7D32),
                                  ),
                                )
                              : const Icon(Icons.gps_fixed, size: 14),
                          label: Text(
                            _isLocating ? 'Locating...' : 'Auto-Locate',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF2E7D32),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            backgroundColor: const Color(0xFF2E7D32).withAlpha(15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        children: [
                          // City / Area Field
                          TextField(
                            controller: _areaController,
                            decoration: InputDecoration(
                              labelText: 'City / Area',
                              errorText: _areaError,
                              prefixIcon: const Icon(Icons.location_city, color: Color(0xFF2E7D32)),
                              hintText: 'e.g. Uttara, Dhaka',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFFE2E8E1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // House & Street Info Field
                          TextField(
                            controller: _houseNoController,
                            decoration: InputDecoration(
                              labelText: 'House & Street Info',
                              errorText: _houseNoError,
                              prefixIcon: const Icon(Icons.home, color: Color(0xFF2E7D32)),
                              hintText: 'e.g. House 12, Road 5, Block C',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFFE2E8E1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 32),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          onPressed: _isSubmitting ? null : _handleSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2E7D32),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                            shadowColor: const Color(0xFF2E7D32).withAlpha(100),
                          ),
                          child: _isSubmitting
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      'Complete Setup',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Icon(Icons.arrow_forward, size: 20),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    Widget? trailing,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: const Color(0xFF2E7D32), size: 22),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E291B),
                    ),
                  ),
                ],
              ),
              if (trailing != null) trailing,
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12.0),
            child: Divider(color: Color(0xFFF1F5F0), height: 1),
          ),
          ...children,
        ],
      ),
    );
  }
}
