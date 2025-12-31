/// FICTIONAL DEVELOPMENT DATA. These are invented names for layout work.
/// They are not real customers and must never be shown as traction.
library;

class FixtureCustomer {
  const FixtureCustomer(this.name, this.balanceKobo, this.lastActivity);
  final String name;
  final int balanceKobo;
  final String lastActivity;
}

const fixtureShopName = 'Sample Provisions (demo)';

const fixtureCustomers = [
  FixtureCustomer('Amina Bello', 450000, 'Credit · rice and oil'),
  FixtureCustomer('Chinedu Okafor', 1275050, 'Paid ₦2,000'),
  FixtureCustomer('Mama Tunde', 89000, 'Credit · sugar'),
  FixtureCustomer('Ibrahim Musa', 0, 'Settled'),
  FixtureCustomer('Grace Eze', -50000, 'Paid ahead'),
  FixtureCustomer('Yusuf Abdullahi', 3200000, 'Credit · bag of beans'),
];
