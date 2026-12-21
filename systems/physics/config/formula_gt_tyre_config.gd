extends Resource
class_name FormulaGTTyreConfig

# Original Formula GT baseline for a compact combined-slip tyre model.
# These are gameplay tuning candidates, not official F1/Pirelli measurements.
@export_range(0.1, 3.0, 0.01) var base_friction_coefficient: float = 1.55
@export_range(250.0, 10000.0, 25.0) var reference_normal_load_n: float = 2500.0
@export_range(0.65, 1.0, 0.01) var load_sensitivity_exponent: float = 0.92

# Force gradients at the reference load.
@export_range(10000.0, 300000.0, 1000.0) var longitudinal_stiffness_n_per_slip: float = 80000.0
@export_range(10000.0, 300000.0, 1000.0) var lateral_stiffness_n_per_rad: float = 85000.0

# First-order transient response represented by physical relaxation lengths.
@export_range(0.02, 2.0, 0.01) var longitudinal_relaxation_length_m: float = 0.35
@export_range(0.02, 2.0, 0.01) var lateral_relaxation_length_m: float = 0.50
@export_range(0.1, 10.0, 0.1) var minimum_slip_speed_mps: float = 2.0
@export_range(0.1, 10.0, 0.1) var minimum_relaxation_speed_mps: float = 0.5

@export_range(0.1, 4.0, 0.05) var maximum_slip_ratio: float = 2.0
@export_range(0.1, 1.5, 0.01) var maximum_slip_angle_rad: float = 1.2
