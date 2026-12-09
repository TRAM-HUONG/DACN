class SinhVienModel {
  static toDashboardDto({ profile, grades, warnings }) {
    return {
      success: true,
      profile,
      grades,
      warnings,
    };
  }

  static toTkbSimulationDto({ totalCredits, warnings, selectedSchedules }) {
    return {
      success: true,
      totalCredits,
      warnings,
      selectedSchedules,
    };
  }
}

module.exports = SinhVienModel;