extends Resource
class_name FormulaGTSuspensionConfig

# Generic original Formula GT setup. Values are tunable simulation parameters,
# not official F1 team specifications or validated real-car measurements.
@export_range(100.0, 2000.0, 1.0) var mass_kg: float = 800.0
@export_range(1.0, 8.0, 0.01) var wheelbase_m: float = 3.60
@export_range(0.8, 2.5, 0.01) var track_width_m: float = 1.60
@export_range(0.1, 1.0, 0.01) var cg_height_m: float = 0.32
@export_range(0.20, 0.80, 0.01) var front_weight_fraction: float = 0.46
@export_range(0.20, 0.80, 0.01) var front_aero_load_fraction: float = 0.44

# This fraction allocates lateral load transfer between the front and rear axles.
# It is a roll-stiffness distribution approximation, not explicit anti-roll-bar geometry.
@export_range(0.05, 0.95, 0.01) var front_roll_stiffness_fraction: float = 0.55
@export var gravity_mps2: float = 9.81

@export_range(10000.0, 300000.0, 1000.0) var front_spring_rate_n_per_m: float = 95000.0
@export_range(10000.0, 300000.0, 1000.0) var rear_spring_rate_n_per_m: float = 105000.0
@export_range(100.0, 30000.0, 100.0) var front_damper_rate_n_s_per_m: float = 7800.0
@export_range(100.0, 30000.0, 100.0) var rear_damper_rate_n_s_per_m: float = 8200.0

@export_range(0.01, 0.20, 0.001) var front_max_compression_m: float = 0.085
@export_range(0.01, 0.20, 0.001) var rear_max_compression_m: float = 0.090
@export_range(0.0, 0.10, 0.001) var front_bump_stop_start_m: float = 0.070
@export_range(0.0, 0.10, 0.001) var rear_bump_stop_start_m: float = 0.075
@export_range(0.0, 1000000.0, 1000.0) var front_bump_stop_rate_n_per_m: float = 260000.0
@export_range(0.0, 1000000.0, 1000.0) var rear_bump_stop_rate_n_per_m: float = 280000.0

@export_range(0.05, 0.80, 0.01) var suspension_mount_height_m: float = 0.28
