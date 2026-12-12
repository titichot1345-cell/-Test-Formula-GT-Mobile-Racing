extends Resource
class_name VehicleConfig

# Baseline generic single-seat formula car configuration.
# These are simulation starting values, not an official team/FIA car specification.
@export var mass_kg: float = 800.0
@export var wheelbase_m: float = 3.60
@export var track_width_m: float = 1.60
@export var cg_height_m: float = 0.32
@export var front_weight_fraction: float = 0.46
@export var yaw_inertia_kg_m2: float = 1450.0

@export var max_engine_power_w: float = 750000.0
@export var max_drive_force_n: float = 14500.0
@export var max_brake_force_n: float = 20000.0
@export var front_brake_bias: float = 0.58

# Coefficients are expressed in SI units: N/(m/s)^2.
@export var aero_drag_coefficient: float = 0.72
@export var aero_downforce_coefficient: float = 2.80
@export var rolling_resistance_n: float = 180.0

@export var peak_tyre_mu: float = 1.75
@export var max_steer_angle_rad: float = 0.42
@export var max_speed_mps: float = 94.0

@export var front_cornering_stiffness_n_per_rad: float = 95000.0
@export var rear_cornering_stiffness_n_per_rad: float = 115000.0
