export default function Overview({ stats, onSelectCard }) {
  const cards = [
    { key: 'users', label: 'Total Platform Users', value: stats.totalUsers ?? 0, target: { tab: 'users', role: '' } },
    { key: 'providers', label: 'Providers', value: stats.totalProviders ?? 0, target: { tab: 'users', role: 'provider' } },
    { key: 'hospitals', label: 'Hospitals', value: stats.totalHospitals ?? 0, target: { tab: 'organizations', type: 'Hospital', status: 'Approved' } },
    { key: 'clinics', label: 'Clinics', value: stats.totalClinics ?? 0, target: { tab: 'organizations', type: 'Clinic', status: 'Approved' } },
    { key: 'labs', label: 'Labs', value: stats.totalLabs ?? 0, target: { tab: 'organizations', type: 'Lab', status: 'Approved' } },
    { key: 'physio', label: 'Physio Centers', value: stats.totalPhysio ?? 0, target: { tab: 'organizations', type: 'PhysiotherapyCenter', status: 'Approved' } },
  ];

  return (
    <>
      <div className="page-header">
        <div className="header-titles">
          <h1>Platform Overview</h1>
          <p>Real-time clinical operations statistics.</p>
        </div>
      </div>

      <div className="kpi-grid">
        {cards.map((card) => (
          <button
            key={card.key}
            type="button"
            className="kpi-card kpi-card-btn"
            onClick={() => onSelectCard?.(card.target)}
          >
            <div className="kpi-body">
              <p className="kpi-label">{card.label}</p>
              <h3>{card.value}</h3>
            </div>
          </button>
        ))}
      </div>
    </>
  );
}