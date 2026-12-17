extends Resource
class_name VehicleConfig

# Generic formula-car baseline. All values are simulation starting points,
# not official team data or a validated real-car setup.
@export var mass_kg: float = 800.0
@export var wheelbase_m: float = 3.60
@export var track_width_m: float = 1.60
@export var cg_height_m: float = 0.32
@export var front_weight_fraction: float = 0.46
@export var yaw_inertia_kg_m2: float = 1450.0
# Principal chassis moments about body X/Y/Z axes (pitch/yaw/roll).
@export var inertia_diagonal_body_kg_m2: Vector3 = Vector3(1250.0, 1450.0, 550.0)

@export var max_engine_power_w: float = 750000.0
@export var max_drive_force_n: float = 14500.0
@export var max_brake_force_n: float = 20000.0
@export_range(0.0, 1.0, 0.01) var front_brake_bias: float = 0.58

# Aerodynamic coefficients: force = coefficient * speed^2.
@export var aero_drag_coefficient: float = 0.72
@export var aero_downforce_coefficient: float = 2.80
@export var rolling_resistance_n: float = 180.0

@export var peak_tyre_mu: float = 1.75
@export var max_steer_angle_rad: float = 0.42
@export var max_speed_mps: float = 94.0
@export var longitudinal_tyre_stiffness_n_per_slip: float = 68000.0

# Cornering stiffness is per individual wheel in this four-wheel model.
@export var front_cornering_stiffness_n_per_rad: float = 47000.0
@export var rear_cornering_stiffness_n_per_rad: float = 57000.0

# Per-axle suspension values.
@export var front_spring_rate_n_per_m: float = 95000.0
@export var rear_spring_rate_n_per_m: float = 105000.0
@export var front_damper_n_s_per_m: float = 7800.0
@export var rear_damper_n_s_per_m: float = 8200.0
@export var front_max_travel_m: float = 0.085
@export var rear_max_travel_m: float = 0.090
@export_range(0.05, 0.95, 0.01) var front_roll_stiffness_fraction: float = 0.55
@export var suspension_damping_ratio: float = 0.88

# Wheel rotational dynamics.
@export var wheel_radius_m: float = 0.36
@export var wheel_inertia_kg_m2: float = 1.25
