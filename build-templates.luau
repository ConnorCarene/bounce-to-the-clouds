local DATA = {
	Puddlehop = { group = "critter", hover = 0, parts = {
		Puddlehop_Body = { "#7FD3E8", false, Vector3.new(-0,1.41,0.16), Vector3.new(1.959,2.619,1.659), 0 },
		Puddlehop_Belly = { "#CDEFF7", false, Vector3.new(0,0.891,-0.613), Vector3.new(1.299,1.261,0.393), 0 },
		Puddlehop_FootL_Thigh = { "#8FD08A", false, Vector3.new(-0.86,0.499,0.27), Vector3.new(0.717,0.839,1.12), 0 },
		Puddlehop_FootR_Thigh = { "#8FD08A", false, Vector3.new(0.861,0.5,0.27), Vector3.new(0.718,0.839,1.118), 0 },
		Puddlehop_FootL = { "#8FD08A", false, Vector3.new(-0.89,0.13,-0.423), Vector3.new(0.716,0.259,0.864), 0 },
		Puddlehop_FootR = { "#8FD08A", false, Vector3.new(0.89,0.13,-0.423), Vector3.new(0.716,0.26,0.865), 0 },
		Puddlehop_ArmL = { "#8FD08A", false, Vector3.new(-0.64,0.785,-0.635), Vector3.new(0.457,0.727,0.709), 0 },
		Puddlehop_ArmR = { "#8FD08A", false, Vector3.new(0.64,0.784,-0.635), Vector3.new(0.458,0.727,0.708), 0 },
		Puddlehop_LilyCap = { "#8FD08A", false, Vector3.new(-0,2.341,0.135), Vector3.new(1.559,0.257,1.409), 0 },
		Puddlehop_Bloom = { "#FBC9DA", false, Vector3.new(0.408,2.52,-0.03), Vector3.new(0.47,0.198,0.481), 0 },
		Puddlehop_BloomHeart = { "#FFF3E2", false, Vector3.new(0.42,2.6,-0.03), Vector3.new(0.179,0.138,0.176), 0 },
		Puddlehop_Outline = { "#4D9DB2", true, Vector3.new(-0,1.41,0.09), Vector3.new(2.026,2.683,1.868), 0 },
		Puddlehop_FootL_Outline = { "#4D9DB2", true, Vector3.new(-0.873,0.458,-0.014), Vector3.new(0.815,0.986,1.753), 0 },
		Puddlehop_FootR_Outline = { "#4D9DB2", true, Vector3.new(0.873,0.459,-0.014), Vector3.new(0.815,0.988,1.755), 0 },
		Puddlehop_ArmL_Outline = { "#4D9DB2", true, Vector3.new(-0.641,0.786,-0.636), Vector3.new(0.528,0.788,0.777), 0 },
		Puddlehop_ArmR_Outline = { "#4D9DB2", true, Vector3.new(0.64,0.784,-0.633), Vector3.new(0.527,0.791,0.77), 0 },
		Eyes_Open = { "#1E2C38", false, Vector3.new(-0,1.61,-0.638), Vector3.new(0.958,0.376,0.122), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(-0.014,1.629,-0.644), Vector3.new(0.816,0.24,0.105), 0 },
		Puddlehop_Blush = { "#F7AFC2", false, Vector3.new(-0,1.316,-0.566), Vector3.new(1.367,0.172,0.152), 0.15 },
		Mouth_Smile = { "#1E2C38", false, Vector3.new(-0,1.251,-0.782), Vector3.new(0.356,0.143,0.079), 0 },
		Eyes_Closed = { "#1E2C38", false, Vector3.new(-0,1.656,-0.631), Vector3.new(1.036,0.166,0.072), 1 },
		Eyes_Sleepy = { "#1E2C38", false, Vector3.new(-0,1.575,-0.646), Vector3.new(1.033,0.142,0.066), 1 },
		Mouth_SmallSmile = { "#1E2C38", false, Vector3.new(-0,1.281,-0.78), Vector3.new(0.22,0.086,0.058), 1 },
		Eyes_Wide = { "#1E2C38", false, Vector3.new(0,1.611,-0.636), Vector3.new(1.002,0.426,0.137), 1 },
		Mouth_O = { "#1E2C38", false, Vector3.new(-0,1.295,-0.755), Vector3.new(0.199,0.266,0.099), 1 },
		Mouth_Grin = { "#1E2C38", false, Vector3.new(-0,1.236,-0.766), Vector3.new(0.411,0.262,0.088), 1 },
	} },
	Dripsnail = { group = "critter", hover = 0, parts = {
		Dripsnail_Body = { "#D8C8F0", false, Vector3.new(0,1.066,0.012), Vector3.new(1.317,2.133,3.532), 0 },
		Dripsnail_Shell = { "#9EDCC8", false, Vector3.new(0,1.708,0.315), Vector3.new(1.48,2.38,2.04), 0 },
		Dripsnail_ShellSwirl = { "#F4FCF9", false, Vector3.new(0,1.579,0.247), Vector3.new(1.479,1.598,1.727), 0 },
		Dripsnail_Feelers = { "#D8C8F0", false, Vector3.new(0.001,2.243,-1.328), Vector3.new(0.937,0.669,0.352), 0 },
		Dripsnail_FeelerTips = { "#BEE9F5", false, Vector3.new(-0,2.65,-1.465), Vector3.new(1.178,0.338,0.339), 0 },
		Dripsnail_Dew = { "#BEE9F5", false, Vector3.new(-0.055,1.8,0.31), Vector3.new(1.449,0.918,1.049), 0 },
		Dripsnail_Outline = { "#9A88BE", true, Vector3.new(-0.02,1.449,0.015), Vector3.new(1.589,2.968,3.61), 0 },
		Dripsnail_Feelers_Outline = { "#9A88BE", true, Vector3.new(-0.001,2.457,-1.412), Vector3.new(1.243,0.788,0.513), 0 },
		Eyes_Open = { "#2C2640", false, Vector3.new(-0,1.624,-1.697), Vector3.new(0.754,0.357,0.152), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(0.002,1.642,-1.704), Vector3.new(0.65,0.214,0.133), 0 },
		Dripsnail_Blush = { "#F6AFC4", false, Vector3.new(-0,1.463,-1.579), Vector3.new(1.024,0.167,0.17), 0.15 },
		Mouth_Smile = { "#2C2640", false, Vector3.new(-0,1.424,-1.757), Vector3.new(0.225,0.097,0.041), 0 },
		Eyes_Closed = { "#2C2640", false, Vector3.new(-0,1.684,-1.693), Vector3.new(0.816,0.141,0.159), 1 },
		Eyes_Sleepy = { "#2C2640", false, Vector3.new(-0,1.586,-1.693), Vector3.new(0.819,0.125,0.156), 1 },
		Mouth_SmallSmile = { "#2C2640", false, Vector3.new(-0,1.44,-1.761), Vector3.new(0.142,0.064,0.041), 1 },
		Eyes_Wide = { "#2C2640", false, Vector3.new(-0,1.622,-1.694), Vector3.new(0.784,0.402,0.167), 1 },
		Mouth_O = { "#2C2640", false, Vector3.new(-0,1.458,-1.751), Vector3.new(0.118,0.158,0.033), 1 },
		Mouth_Grin = { "#2C2640", false, Vector3.new(-0,1.435,-1.749), Vector3.new(0.245,0.15,0.036), 1 },
	} },
	Prismole = { group = "critter", hover = 0, parts = {
		Prismole_Body = { "#AFC3EA", false, Vector3.new(-0,1.008,-0.146), Vector3.new(2.243,2.016,2.983), 0 },
		Prismole_Belly = { "#F2F4FB", false, Vector3.new(0.002,0.494,-0.983), Vector3.new(1.39,0.81,1.05), 0 },
		Prismole_Nose = { "#F59FB5", false, Vector3.new(0,1.107,-1.644), Vector3.new(0.34,0.277,0.279), 0 },
		Prismole_ArmL = { "#F59FB5", false, Vector3.new(-0.86,0.357,-0.809), Vector3.new(0.677,0.398,0.925), 0 },
		Prismole_ArmR = { "#F59FB5", false, Vector3.new(0.86,0.357,-0.809), Vector3.new(0.677,0.399,0.926), 0 },
		Prismole_FootL = { "#F59FB5", false, Vector3.new(-0.62,0.197,0.926), Vector3.new(0.519,0.299,0.637), 0 },
		Prismole_FootR = { "#F59FB5", false, Vector3.new(0.62,0.197,0.926), Vector3.new(0.519,0.299,0.636), 0 },
		Prismole_Crystal = { "#DDF4FF", false, Vector3.new(-0.021,2.343,-0.274), Vector3.new(0.936,0.909,0.674), 0 },
		Prismole_Ears = { "#8FA4D6", false, Vector3.new(0,1.677,-0.124), Vector3.new(1.839,0.4,0.26), 0 },
		Prismole_Tail = { "#F59FB5", false, Vector3.new(-0,0.677,1.462), Vector3.new(0.238,0.376,0.644), 0 },
		Prismole_Outline = { "#7D8FB8", true, Vector3.new(-0,1.008,-0.219), Vector3.new(2.314,2.085,3.199), 0 },
		Prismole_ArmL_Outline = { "#7D8FB8", true, Vector3.new(-0.861,0.358,-0.81), Vector3.new(0.747,0.467,0.996), 0 },
		Prismole_ArmR_Outline = { "#7D8FB8", true, Vector3.new(0.86,0.357,-0.809), Vector3.new(0.749,0.468,0.996), 0 },
		Prismole_FootL_Outline = { "#7D8FB8", true, Vector3.new(-0.62,0.197,0.923), Vector3.new(0.588,0.361,0.7), 0 },
		Prismole_FootR_Outline = { "#7D8FB8", true, Vector3.new(0.621,0.197,0.925), Vector3.new(0.586,0.369,0.706), 0 },
		Prismole_Crystal_Outline = { "#7D8FB8", true, Vector3.new(-0.022,2.362,-0.274), Vector3.new(1.019,1.051,0.794), 0 },
		Prismole_Tail_Outline = { "#7D8FB8", true, Vector3.new(-0,0.677,1.447), Vector3.new(0.303,0.444,0.741), 0 },
		Eyes_Open = { "#262B40", false, Vector3.new(-0,1.345,-1.067), Vector3.new(1.058,0.356,0.228), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(0.012,1.365,-1.06), Vector3.new(0.957,0.209,0.176), 0 },
		Prismole_Blush = { "#F7AFC2", false, Vector3.new(-0,1.113,-0.922), Vector3.new(1.486,0.167,0.179), 0.15 },
		Mouth_Smile = { "#262B40", false, Vector3.new(-0,0.78,-1.365), Vector3.new(0.226,0.075,0.103), 0 },
		Eyes_Closed = { "#262B40", false, Vector3.new(-0,1.408,-1.056), Vector3.new(1.11,0.135,0.193), 1 },
		Eyes_Sleepy = { "#262B40", false, Vector3.new(-0,1.319,-1.063), Vector3.new(1.117,0.122,0.199), 1 },
		Mouth_SmallSmile = { "#262B40", false, Vector3.new(-0,0.786,-1.392), Vector3.new(0.146,0.057,0.07), 1 },
		Eyes_Wide = { "#262B40", false, Vector3.new(-0,1.341,-1.07), Vector3.new(1.088,0.403,0.261), 1 },
		Mouth_O = { "#262B40", false, Vector3.new(-0,0.813,-1.404), Vector3.new(0.116,0.105,0.206), 1 },
		Mouth_Grin = { "#262B40", false, Vector3.new(-0,0.801,-1.379), Vector3.new(0.249,0.087,0.201), 1 },
	} },
	Wellyduck = { group = "critter", hover = 0, parts = {
		Wellyduck_Body = { "#BDEBDD", false, Vector3.new(0,0.989,0.403), Vector3.new(1.639,1.4,2.083), 0 },
		Wellyduck_Belly = { "#F7FCFA", false, Vector3.new(-0.001,0.899,-0.599), Vector3.new(1.058,0.986,0.41), 0 },
		Wellyduck_Head = { "#BDEBDD", false, Vector3.new(-0,1.946,-0.424), Vector3.new(1.557,1.261,1.399), 0 },
		Wellyduck_Beak = { "#F9A97F", false, Vector3.new(-0,1.769,-1.154), Vector3.new(0.639,0.28,0.581), 0 },
		Wellyduck_WingL = { "#BDEBDD", false, Vector3.new(-0.804,1.109,0.239), Vector3.new(0.359,0.639,1.126), 0 },
		Wellyduck_WingR = { "#BDEBDD", false, Vector3.new(0.804,1.109,0.241), Vector3.new(0.359,0.639,1.129), 0 },
		Wellyduck_FootL = { "#EC6F88", false, Vector3.new(-0.36,0.371,-0.209), Vector3.new(0.537,0.743,0.869), 0 },
		Wellyduck_FootR = { "#EC6F88", false, Vector3.new(0.359,0.373,-0.209), Vector3.new(0.538,0.746,0.869), 0 },
		Wellyduck_FootL_Cuff = { "#F7FCFA", false, Vector3.new(-0.5,0.641,-0.049), Vector3.new(0.297,0.159,0.528), 0 },
		Wellyduck_FootR_Cuff = { "#F7FCFA", false, Vector3.new(0.5,0.641,-0.049), Vector3.new(0.298,0.148,0.528), 0 },
		Wellyduck_Hat = { "#EC6F88", false, Vector3.new(0,2.564,-0.276), Vector3.new(1.951,0.65,2.048), 0 },
		Wellyduck_HatDrop = { "#CDEFF7", false, Vector3.new(-0,3.048,-0.324), Vector3.new(0.258,0.497,0.259), 0 },
		Wellyduck_Outline = { "#6FAF9F", true, Vector3.new(-0.001,1.793,-0), Vector3.new(2.061,3.075,2.955), 0 },
		Wellyduck_WingL_Outline = { "#6FAF9F", true, Vector3.new(-0.802,1.109,0.24), Vector3.new(0.434,0.706,1.196), 0 },
		Wellyduck_WingR_Outline = { "#6FAF9F", true, Vector3.new(0.803,1.109,0.24), Vector3.new(0.435,0.704,1.195), 0 },
		Wellyduck_FootL_Outline = { "#6FAF9F", true, Vector3.new(-0.331,0.434,-0.181), Vector3.new(0.729,0.939,0.983), 0 },
		Wellyduck_FootR_Outline = { "#6FAF9F", true, Vector3.new(0.335,0.434,-0.181), Vector3.new(0.721,0.939,0.983), 0 },
		Eyes_Open = { "#22363A", false, Vector3.new(-0,2.028,-1.053), Vector3.new(0.921,0.359,0.15), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(-0.002,2.045,-1.058), Vector3.new(0.816,0.219,0.126), 0 },
		Wellyduck_Blush = { "#F7B0BB", false, Vector3.new(-0,1.825,-0.916), Vector3.new(1.286,0.164,0.158), 0.15 },
		Mouth_Smile = { "#22363A", false, Vector3.new(-0,1.564,-0.983), Vector3.new(0.164,0.07,0.063), 0 },
		Eyes_Closed = { "#22363A", false, Vector3.new(-0,2.083,-1.052), Vector3.new(0.986,0.146,0.167), 1 },
		Eyes_Sleepy = { "#22363A", false, Vector3.new(-0,1.986,-1.052), Vector3.new(0.988,0.126,0.163), 1 },
		Mouth_SmallSmile = { "#22363A", false, Vector3.new(-0,1.573,-0.991), Vector3.new(0.106,0.053,0.051), 1 },
		Eyes_Wide = { "#22363A", false, Vector3.new(-0,2.027,-1.049), Vector3.new(0.952,0.406,0.165), 1 },
		Mouth_O = { "#22363A", false, Vector3.new(-0,1.596,-0.982), Vector3.new(0.081,0.087,0.068), 1 },
		Mouth_Grin = { "#22363A", false, Vector3.new(-0,1.591,-0.985), Vector3.new(0.173,0.081,0.078), 1 },
	} },
	Drizzolotl = { group = "critter", hover = 0, parts = {
		Drizzolotl_Body = { "#F9C4D8", false, Vector3.new(0,0.904,0.022), Vector3.new(1.359,1.092,2.475), 0 },
		Drizzolotl_Belly = { "#FFF3F6", false, Vector3.new(0,0.436,-0.268), Vector3.new(1.244,0.379,1.884), 0 },
		Drizzolotl_Head = { "#F9C4D8", false, Vector3.new(-0,1.256,-1.362), Vector3.new(2.118,1.386,1.515), 0 },
		Drizzolotl_Jaw = { "#FFF3F6", false, Vector3.new(-0.002,0.69,-1.519), Vector3.new(1.951,0.44,1.071), 0 },
		Drizzolotl_WingL = { "#8C9CF0", false, Vector3.new(-1.224,1.618,-1.004), Vector3.new(1.265,1.628,0.429), 0 },
		Drizzolotl_WingR = { "#8C9CF0", false, Vector3.new(1.224,1.615,-1.005), Vector3.new(1.265,1.626,0.429), 0 },
		Drizzolotl_LegFL = { "#F9C4D8", false, Vector3.new(-0.568,0.405,-0.775), Vector3.new(0.522,0.809,0.426), 0 },
		Drizzolotl_LegFR = { "#F9C4D8", false, Vector3.new(0.565,0.405,-0.775), Vector3.new(0.527,0.808,0.426), 0 },
		Drizzolotl_LegBL = { "#F9C4D8", false, Vector3.new(-0.533,0.404,0.211), Vector3.new(0.512,0.809,0.398), 0 },
		Drizzolotl_LegBR = { "#F9C4D8", false, Vector3.new(0.532,0.404,0.211), Vector3.new(0.513,0.807,0.397), 0 },
		Drizzolotl_Tail = { "#8C9CF0", false, Vector3.new(0,0.852,1.294), Vector3.new(0.356,1.245,1.678), 0 },
		Drizzolotl_Fin = { "#8C9CF0", false, Vector3.new(-0,1.311,-0.058), Vector3.new(0.256,0.641,1.671), 0 },
		Drizzolotl_Outline = { "#C783A4", true, Vector3.new(-0,1.098,-0.43), Vector3.new(2.19,1.774,3.447), 0 },
		Drizzolotl_WingL_Outline = { "#C783A4", true, Vector3.new(-1.221,1.615,-1.006), Vector3.new(1.331,1.698,0.497), 0 },
		Drizzolotl_WingR_Outline = { "#C783A4", true, Vector3.new(1.221,1.616,-1.009), Vector3.new(1.329,1.694,0.49), 0 },
		Drizzolotl_LegFL_Outline = { "#C783A4", true, Vector3.new(-0.566,0.406,-0.774), Vector3.new(0.591,0.876,0.495), 0 },
		Drizzolotl_LegFR_Outline = { "#C783A4", true, Vector3.new(0.567,0.406,-0.773), Vector3.new(0.587,0.875,0.494), 0 },
		Drizzolotl_LegBL_Outline = { "#C783A4", true, Vector3.new(-0.525,0.406,0.21), Vector3.new(0.598,0.872,0.469), 0 },
		Drizzolotl_LegBR_Outline = { "#C783A4", true, Vector3.new(0.529,0.407,0.211), Vector3.new(0.591,0.874,0.465), 0 },
		Drizzolotl_Tail_Outline = { "#C783A4", true, Vector3.new(0.001,0.858,1.274), Vector3.new(0.426,1.319,1.793), 0 },
		Drizzolotl_Fin_Outline = { "#C783A4", true, Vector3.new(0,1.309,-0.081), Vector3.new(0.318,0.702,1.789), 0 },
		Eyes_Open = { "#33233A", false, Vector3.new(-0,1.347,-1.996), Vector3.new(1.334,0.359,0.171), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(0.009,1.365,-2.004), Vector3.new(1.211,0.213,0.151), 0 },
		Drizzolotl_Blush = { "#F58FB0", false, Vector3.new(-0,1.08,-1.89), Vector3.new(1.79,0.166,0.159), 0.15 },
		Mouth_Smile = { "#33233A", false, Vector3.new(-0,1.054,-2.107), Vector3.new(0.389,0.145,0.053), 0 },
		Eyes_Closed = { "#33233A", false, Vector3.new(-0,1.404,-2), Vector3.new(1.391,0.145,0.166), 1 },
		Eyes_Sleepy = { "#33233A", false, Vector3.new(-0,1.316,-2.002), Vector3.new(1.398,0.129,0.162), 1 },
		Mouth_SmallSmile = { "#33233A", false, Vector3.new(-0,1.083,-2.118), Vector3.new(0.239,0.088,0.045), 1 },
		Eyes_Wide = { "#33233A", false, Vector3.new(-0,1.345,-1.992), Vector3.new(1.369,0.406,0.189), 1 },
		Mouth_O = { "#33233A", false, Vector3.new(-0,1.117,-2.101), Vector3.new(0.222,0.286,0.062), 1 },
		Mouth_Grin = { "#33233A", false, Vector3.new(0,1.052,-2.09), Vector3.new(0.466,0.263,0.082), 1 },
	} },
	Brollyfish = { group = "critter", hover = 1.0, parts = {
		Brollyfish_Body = { "#8E9BF0", false, Vector3.new(0,1.995,0.012), Vector3.new(2.243,1.182,2.243), 0 },
		Brollyfish_BodyPanels = { "#F1F4FF", false, Vector3.new(-0,1.995,0.012), Vector3.new(2.07,1.182,2.07), 0 },
		Brollyfish_Ferrule = { "#F6A27C", false, Vector3.new(-0,2.764,0.012), Vector3.new(0.252,0.522,0.252), 0 },
		Brollyfish_Tail_Handle = { "#F6A27C", false, Vector3.new(-0,0.836,-0.21), Vector3.new(0.195,1.671,0.639), 0 },
		Brollyfish_Tail = { "#BFE6F5", false, Vector3.new(-0,1.026,0.012), Vector3.new(1.349,1.232,1.42), 0 },
		Brollyfish_Outline = { "#5F69B8", true, Vector3.new(0,2.207,0.012), Vector3.new(2.308,1.698,2.308), 0 },
		Brollyfish_Tail_Outline = { "#5F69B8", true, Vector3.new(0.002,0.838,0.014), Vector3.new(1.416,1.744,1.487), 0 },
		Eyes_Open = { "#232748", false, Vector3.new(-0,1.855,-0.989), Vector3.new(1.067,0.312,0.15), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(0.005,1.871,-0.995), Vector3.new(0.976,0.183,0.132), 0 },
		Brollyfish_Blush = { "#F7AFC6", false, Vector3.new(-0,1.705,-0.858), Vector3.new(1.538,0.143,0.139), 0.15 },
		Mouth_Smile = { "#232748", false, Vector3.new(-0,1.611,-1.115), Vector3.new(0.232,0.095,0.038), 0 },
		Eyes_Closed = { "#232748", false, Vector3.new(-0,1.909,-0.991), Vector3.new(1.12,0.118,0.14), 1 },
		Eyes_Sleepy = { "#232748", false, Vector3.new(-0,1.826,-0.994), Vector3.new(1.123,0.106,0.138), 1 },
		Mouth_SmallSmile = { "#232748", false, Vector3.new(-0,1.628,-1.117), Vector3.new(0.144,0.06,0.036), 1 },
		Eyes_Wide = { "#232748", false, Vector3.new(-0,1.853,-0.986), Vector3.new(1.094,0.353,0.166), 1 },
		Mouth_O = { "#232748", false, Vector3.new(-0,1.646,-1.108), Vector3.new(0.126,0.168,0.024), 1 },
		Mouth_Grin = { "#232748", false, Vector3.new(-0,1.616,-1.106), Vector3.new(0.267,0.158,0.028), 1 },
	} },
	Raincoon = { group = "critter", hover = 0, parts = {
		Raincoon_Body = { "#F58F66", false, Vector3.new(0,0.969,-0.344), Vector3.new(1.719,1.476,1.599), 0 },
		Raincoon_Hood = { "#F58F66", false, Vector3.new(0,2.311,-0.392), Vector3.new(1.879,1.833,1.433), 0 },
		Raincoon_Head = { "#C5CCDD", false, Vector3.new(-0,2.048,-0.936), Vector3.new(1.439,1.194,0.734), 0 },
		Raincoon_Mask = { "#8791B4", false, Vector3.new(0.004,2.089,-1.158), Vector3.new(1.25,0.392,0.284), 0 },
		Raincoon_Muzzle = { "#F8FAFE", false, Vector3.new(0,1.831,-1.29), Vector3.new(0.558,0.4,0.466), 0 },
		Raincoon_Ears = { "#C5CCDD", false, Vector3.new(-0,2.891,-0.405), Vector3.new(1.735,0.536,0.298), 0 },
		Raincoon_Buttons = { "#F8FAFE", false, Vector3.new(-0,1.102,-1.133), Vector3.new(0.154,0.454,0.155), 0 },
		Raincoon_ArmL = { "#F58F66", false, Vector3.new(-0.711,1.196,-0.688), Vector3.new(0.575,0.767,0.707), 0 },
		Raincoon_ArmR = { "#F58F66", false, Vector3.new(0.711,1.196,-0.688), Vector3.new(0.575,0.767,0.707), 0 },
		Raincoon_ArmL_Paw = { "#6C759A", false, Vector3.new(-0.82,0.931,-0.923), Vector3.new(0.336,0.295,0.334), 0 },
		Raincoon_ArmR_Paw = { "#6C759A", false, Vector3.new(0.82,0.931,-0.924), Vector3.new(0.336,0.297,0.337), 0 },
		Raincoon_FootL = { "#7FC9DA", false, Vector3.new(-0.38,0.311,-0.628), Vector3.new(0.522,0.621,0.826), 0 },
		Raincoon_FootR = { "#7FC9DA", false, Vector3.new(0.38,0.309,-0.628), Vector3.new(0.522,0.617,0.825), 0 },
		Raincoon_Tail = { "#C5CCDD", false, Vector3.new(-0,0.799,0.78), Vector3.new(0.606,1.118,1.566), 0 },
		Raincoon_Tail_Stripes = { "#6C759A", false, Vector3.new(-0,0.941,1.057), Vector3.new(0.607,1.418,1.016), 0 },
		Raincoon_Outline = { "#A85A42", true, Vector3.new(0.001,1.731,-0.534), Vector3.new(1.948,3.069,2.045), 0 },
		Raincoon_ArmL_Outline = { "#A85A42", true, Vector3.new(-0.717,1.175,-0.719), Vector3.new(0.671,0.88,0.833), 0 },
		Raincoon_ArmR_Outline = { "#A85A42", true, Vector3.new(0.714,1.173,-0.717), Vector3.new(0.675,0.88,0.834), 0 },
		Raincoon_FootL_Outline = { "#A85A42", true, Vector3.new(-0.38,0.356,-0.627), Vector3.new(0.586,0.779,0.89), 0 },
		Raincoon_FootR_Outline = { "#A85A42", true, Vector3.new(0.38,0.354,-0.628), Vector3.new(0.588,0.778,0.895), 0 },
		Raincoon_Tail_Outline = { "#A85A42", true, Vector3.new(0,0.94,0.766), Vector3.new(0.678,1.489,1.666), 0 },
		Eyes_Open = { "#1F2438", false, Vector3.new(-0,2.091,-1.264), Vector3.new(0.793,0.355,0.131), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(-0.002,2.109,-1.269), Vector3.new(0.675,0.218,0.114), 0 },
		Raincoon_Blush = { "#F7AFB8", false, Vector3.new(-0,1.895,-1.139), Vector3.new(1.093,0.159,0.156), 0.15 },
		Mouth_Smile = { "#1F2438", false, Vector3.new(-0,1.69,-1.464), Vector3.new(0.177,0.073,0.067), 0 },
		Raincoon_Nose = { "#4A5072", false, Vector3.new(-0,1.904,-1.511), Vector3.new(0.198,0.151,0.108), 0 },
		Eyes_Closed = { "#1F2438", false, Vector3.new(-0,2.145,-1.259), Vector3.new(0.864,0.146,0.141), 1 },
		Eyes_Sleepy = { "#1F2438", false, Vector3.new(-0,2.049,-1.259), Vector3.new(0.862,0.126,0.138), 1 },
		Mouth_SmallSmile = { "#1F2438", false, Vector3.new(-0,1.699,-1.477), Vector3.new(0.114,0.054,0.052), 1 },
		Eyes_Wide = { "#1F2438", false, Vector3.new(-0,2.091,-1.26), Vector3.new(0.826,0.4,0.143), 1 },
		Mouth_O = { "#1F2438", false, Vector3.new(-0,1.727,-1.467), Vector3.new(0.087,0.091,0.082), 1 },
		Mouth_Grin = { "#1F2438", false, Vector3.new(-0,1.718,-1.467), Vector3.new(0.185,0.085,0.094), 1 },
	} },
	Drizzlesaur = { group = "critter", hover = 0, parts = {
		Drizzlesaur_Body = { "#66CBCB", false, Vector3.new(0,1.881,-0.554), Vector3.new(1.889,2.621,3.158), 0 },
		Drizzlesaur_Belly = { "#EEFBF5", false, Vector3.new(0,1.137,-0.388), Vector3.new(1.788,2.046,2.671), 0 },
		Drizzlesaur_Tail = { "#66CBCB", false, Vector3.new(0,0.62,1.264), Vector3.new(0.789,0.928,1.502), 0 },
		Drizzlesaur_Tail_Drop = { "#C3B4F4", false, Vector3.new(-0,1.138,1.966), Vector3.new(0.341,0.603,0.341), 0 },
		Drizzlesaur_LegFL = { "#66CBCB", false, Vector3.new(-1.021,0.377,-0.658), Vector3.new(1.14,0.744,0.708), 0 },
		Drizzlesaur_LegFR = { "#66CBCB", false, Vector3.new(1.024,0.377,-0.658), Vector3.new(1.133,0.745,0.707), 0 },
		Drizzlesaur_LegBL = { "#66CBCB", false, Vector3.new(-0.946,0.34,0.544), Vector3.new(0.962,0.68,0.678), 0 },
		Drizzlesaur_LegBR = { "#66CBCB", false, Vector3.new(0.946,0.34,0.544), Vector3.new(0.962,0.68,0.677), 0 },
		Drizzlesaur_Pearls = { "#C3B4F4", false, Vector3.new(0,1.545,0.052), Vector3.new(1.167,0.558,1.209), 0 },
		Drizzlesaur_Crest = { "#F9B6C9", false, Vector3.new(-0,2.997,-1.106), Vector3.new(0.118,0.901,0.739), 0 },
		Drizzlesaur_Ears = { "#F9B6C9", false, Vector3.new(-0,2.868,-1.263), Vector3.new(1.608,0.216,0.157), 0 },
		Drizzlesaur_Outline = { "#3C8F98", true, Vector3.new(-0.001,1.816,-0.553), Vector3.new(1.957,3.471,3.226), 0 },
		Drizzlesaur_Tail_Outline = { "#3C8F98", true, Vector3.new(-0,0.801,1.257), Vector3.new(0.86,1.356,1.825), 0 },
		Drizzlesaur_LegFL_Outline = { "#3C8F98", true, Vector3.new(-1.022,0.375,-0.661), Vector3.new(1.216,0.816,0.777), 0 },
		Drizzlesaur_LegFR_Outline = { "#3C8F98", true, Vector3.new(1.023,0.375,-0.661), Vector3.new(1.22,0.816,0.779), 0 },
		Drizzlesaur_LegBL_Outline = { "#3C8F98", true, Vector3.new(-0.946,0.339,0.547), Vector3.new(1.032,0.749,0.74), 0 },
		Drizzlesaur_LegBR_Outline = { "#3C8F98", true, Vector3.new(0.946,0.342,0.547), Vector3.new(1.032,0.747,0.738), 0 },
		Eyes_Open = { "#1B3038", false, Vector3.new(-0,2.771,-1.957), Vector3.new(0.845,0.304,0.191), 0 },
		Eyes_Highlights = { "#FFFFFF", false, Vector3.new(0.01,2.79,-1.959), Vector3.new(0.773,0.182,0.157), 0 },
		Drizzlesaur_Blush = { "#F9AEBB", false, Vector3.new(-0,2.583,-1.835), Vector3.new(1.021,0.141,0.201), 0.15 },
		Mouth_Smile = { "#1B3038", false, Vector3.new(-0,2.437,-2.111), Vector3.new(0.234,0.092,0.052), 0 },
		Drizzlesaur_Nostrils = { "#3C8F98", false, Vector3.new(-0,2.62,-2.119), Vector3.new(0.19,0.061,0.03), 0 },
		Eyes_Closed = { "#1B3038", false, Vector3.new(-0,2.824,-1.952), Vector3.new(0.878,0.12,0.19), 1 },
		Eyes_Sleepy = { "#1B3038", false, Vector3.new(-0,2.747,-1.956), Vector3.new(0.884,0.106,0.189), 1 },
		Mouth_SmallSmile = { "#1B3038", false, Vector3.new(-0,2.453,-2.122), Vector3.new(0.146,0.06,0.043), 1 },
		Eyes_Wide = { "#1B3038", false, Vector3.new(-0,2.768,-1.956), Vector3.new(0.867,0.343,0.214), 1 },
		Mouth_O = { "#1B3038", false, Vector3.new(-0,2.477,-2.11), Vector3.new(0.126,0.155,0.066), 1 },
		Mouth_Grin = { "#1B3038", false, Vector3.new(-0,2.45,-2.101), Vector3.new(0.264,0.141,0.079), 1 },
	} },
	Puddle = { group = "hide", hover = 0, parts = {
		Puddle_Still_E3F4FB = { "#E3F4FB", false, Vector3.new(0.0522,0.0203,0.0512), Vector3.new(3.59,0.458,3.196), 0 },
		Puddle_Still_BFE6F5 = { "#BFE6F5", false, Vector3.new(0.0467,0.0189,0.0616), Vector3.new(3.366,0.545,2.953), 0 },
		Puddle_Still_FFFFFF = { "#FFFFFF", false, Vector3.new(-0.066,0.2232,-0.1337), Vector3.new(1.825,0.077,1.189), 0 },
		Puddle_TellHead_8FC9E8 = { "#8FC9E8", false, Vector3.new(0.0003,0.3001,0.0032), Vector3.new(1.318,1.196,1.111), 0 },
		Puddle_TellFace_33262E = { "#33262E", false, Vector3.new(-0.0019,0.7231,-0.4), Vector3.new(0.807,0.307,0.147), 0 },
		Puddle_TellFace_FFFFFF = { "#FFFFFF", false, Vector3.new(-0.0346,0.7768,-0.4629), Vector3.new(0.653,0.059,0.064), 0 },
		Puddle_TellFeet_E8F6FF = { "#E8F6FF", false, Vector3.new(0.0006,0.3759,0.2296), Vector3.new(2.185,0.289,1.153), 0 },
		Puddle_Still_Outline = { "#7FB6CC", true, Vector3.new(0.046,0.02,0.0532), Vector3.new(3.682,0.629,3.352), 0 },
		Puddle_TellHead_Outline = { "#7FB6CC", true, Vector3.new(0.0069,0.295,-0.0021), Vector3.new(1.382,1.265,1.183), 0 },
		Puddle_TellFeet_Outline = { "#7FB6CC", true, Vector3.new(-0,0.3803,0.2362), Vector3.new(2.27,0.371,1.24), 0 },
	} },
	Barrel = { group = "hide", hover = 0, parts = {
		Barrel_Still_C99B73 = { "#C99B73", false, Vector3.new(-0.0035,0.9521,0.0066), Vector3.new(2.423,1.853,2.418), 0 },
		Barrel_Still_8FA0C9 = { "#8FA0C9", false, Vector3.new(-0,0.9347,-0.1358), Vector3.new(2.49,1.261,2.761), 0 },
		Barrel_Still_8FD3EC = { "#8FD3EC", false, Vector3.new(-0.0002,1.7,-0.0003), Vector3.new(2.038,0.12,2.035), 0 },
		Barrel_TellHead_C5CCDD = { "#C5CCDD", false, Vector3.new(0.0004,2.0206,-0.0501), Vector3.new(1.436,1.226,1.305), 0 },
		Barrel_TellFace_33262E = { "#33262E", false, Vector3.new(-0.0009,2.0487,-0.62), Vector3.new(0.73,0.336,0.161), 0 },
		Barrel_TellFace_FFFFFF = { "#FFFFFF", false, Vector3.new(-0.0348,2.1108,-0.6889), Vector3.new(0.565,0.067,0.068), 0 },
		Barrel_Still_Outline = { "#7D5A41", true, Vector3.new(-0.0011,0.953,-0.138), Vector3.new(2.565,1.934,2.83), 0 },
		Barrel_TellHead_Outline = { "#7D5A41", true, Vector3.new(0.0048,2.0132,-0.0477), Vector3.new(1.493,1.289,1.391), 0 },
	} },
	Brolly = { group = "hide", hover = 0, parts = {
		Brolly_Canopy_F08FB0 = { "#F08FB0", false, Vector3.new(-0.0001,1.9332,0.0435), Vector3.new(3.237,1.826,3.202), 0 },
		Brolly_Canopy_FFF4F0 = { "#FFF4F0", false, Vector3.new(-0.0002,1.9339,0.0438), Vector3.new(3.236,1.822,3.202), 0 },
		Brolly_Canopy_C99B73 = { "#C99B73", false, Vector3.new(-0,2.9156,0.2393), Vector3.new(0.197,0.465,0.198), 0 },
		Brolly_Still_C99B73 = { "#C99B73", false, Vector3.new(-0.0004,1.2838,-0.2085), Vector3.new(0.166,2.569,0.55), 0 },
		Brolly_TellFeet_EC6F88 = { "#EC6F88", false, Vector3.new(0.0119,0.1971,-0.9504), Vector3.new(1.172,0.389,0.704), 0 },
		Brolly_TellHead_BDEBDD = { "#BDEBDD", false, Vector3.new(0.0031,0.8476,-0.3485), Vector3.new(1.433,1.234,1.229), 0 },
		Brolly_TellFace_33262E = { "#33262E", false, Vector3.new(-0.0008,0.9787,-0.92), Vector3.new(0.727,0.335,0.161), 0 },
		Brolly_TellFace_FFFFFF = { "#FFFFFF", false, Vector3.new(-0.035,1.0435,-0.9889), Vector3.new(0.565,0.055,0.067), 0 },
		Brolly_Canopy_Outline = { "#A4557A", true, Vector3.new(0.0012,2.0702,0.0431), Vector3.new(3.315,2.22,3.288), 0 },
		Brolly_Still_Outline = { "#A4557A", true, Vector3.new(-0,1.2838,-0.2058), Vector3.new(0.25,2.638,0.629), 0 },
		Brolly_TellFeet_Outline = { "#A4557A", true, Vector3.new(0.0057,0.2,-0.9475), Vector3.new(1.257,0.464,0.793), 0 },
		Brolly_TellHead_Outline = { "#A4557A", true, Vector3.new(0.0011,0.8566,-0.3501), Vector3.new(1.503,1.3,1.311), 0 },
	} },
	Lily = { group = "hide", hover = 0, parts = {
		Lily_Pad_7CC79A = { "#7CC79A", false, Vector3.new(-0.002,0.5498,-0.0021), Vector3.new(3.895,0.26,3.896), 0 },
		Lily_Pad_A5DDB4 = { "#A5DDB4", false, Vector3.new(-0.0454,0.61,0.0013), Vector3.new(3.786,0.136,3.843), 0 },
		Lily_Still_A5DDB4 = { "#A5DDB4", false, Vector3.new(-1.6227,0.4418,0.9825), Vector3.new(1.396,0.255,1.39), 0 },
		Lily_Still_7CC79A = { "#7CC79A", false, Vector3.new(-0.7701,0.275,0.4496), Vector3.new(1.792,0.807,1.151), 0 },
		Lily_Pad_F9BFD6 = { "#F9BFD6", false, Vector3.new(0.8513,0.6838,0.5515), Vector3.new(1.16,0.664,1.285), 0 },
		Lily_Pad_FFE9C9 = { "#FFE9C9", false, Vector3.new(0.8504,0.848,0.5502), Vector3.new(0.318,0.314,0.316), 0 },
		Lily_TellHead_7FD3E8 = { "#7FD3E8", false, Vector3.new(-0.1003,0.5257,-1.3029), Vector3.new(1.239,1.006,0.873), 0 },
		Lily_TellFace_33262E = { "#33262E", false, Vector3.new(-0.0964,0.8806,-1.6001), Vector3.new(0.743,0.291,0.146), 0 },
		Lily_TellFace_FFFFFF = { "#FFFFFF", false, Vector3.new(-0.1279,0.9373,-1.6636), Vector3.new(0.568,0.055,0.055), 0 },
		Lily_Pad_Outline = { "#4B8F6E", true, Vector3.new(-0.0142,0.6846,-0.009), Vector3.new(4.305,0.754,4.32), 0 },
		Lily_Still_Outline = { "#4B8F6E", true, Vector3.new(-1.131,0.274,0.8046), Vector3.new(2.548,0.877,1.916), 0 },
		Lily_TellHead_Outline = { "#4B8F6E", true, Vector3.new(-0.1017,0.5312,-1.2927), Vector3.new(1.28,1.088,0.928), 0 },
	} },
	UmbrellaTree = { group = "kit", hover = 0, parts = {
		UmbrellaTree_Still_D9B48C = { "#D9B48C", false, Vector3.new(-0.0143,2.2999,-0.0082), Vector3.new(2.371,5.04,2.351), 0 },
		UmbrellaTree_Still_B9A7EE = { "#B9A7EE", false, Vector3.new(-0.0003,3.7307,0.0007), Vector3.new(3.897,1.969,3.897), 0 },
		UmbrellaTree_Still_F7F1FF = { "#F7F1FF", false, Vector3.new(0.0003,3.7305,0.0003), Vector3.new(3.896,1.969,3.898), 0 },
		UmbrellaTree_Still_BFE6F5 = { "#BFE6F5", false, Vector3.new(-0.0012,4.9167,0.0011), Vector3.new(0.276,0.546,0.276), 0 },
		UmbrellaTree_Still_Outline = { "#7D6BB5", true, Vector3.new(-0.0048,2.4709,0.0001), Vector3.new(3.97,5.48,3.979), 0 },
	} },
	DropHut = { group = "kit", hover = 0, parts = {
		DropHut_Still_FFF7EC = { "#FFF7EC", false, Vector3.new(0.0001,0.686,-0), Vector3.new(2.416,1.432,2.417), 0 },
		DropHut_Still_7FC3E0 = { "#7FC3E0", false, Vector3.new(0.0002,2.745,-0.0006), Vector3.new(3.516,2.81,3.515), 0 },
		DropHut_Still_9AD3EA = { "#9AD3EA", false, Vector3.new(0.0003,2.5839,-0.0007), Vector3.new(3.525,2.628,3.525), 0 },
		DropHut_Still_F6E7CF = { "#F6E7CF", false, Vector3.new(0.0061,1.33,-0.0038), Vector3.new(3.486,0.18,3.489), 0 },
		DropHut_Still_EE9AA8 = { "#EE9AA8", false, Vector3.new(0,0.4296,-1.1601), Vector3.new(0.735,0.899,0.295), 0 },
		DropHut_Still_FFE7B8 = { "#FFE7B8", false, Vector3.new(-0.0013,1.4508,-0.9319), Vector3.new(2.292,2.001,0.896), 0 },
		DropHut_Still_EAF7FD = { "#EAF7FD", false, Vector3.new(0.001,4.2717,-0.0007), Vector3.new(0.289,0.596,0.29), 0 },
		DropHut_Still_8FA0C9 = { "#8FA0C9", false, Vector3.new(-1.5368,0.7422,0.3426), Vector3.new(0.375,1.494,0.233), 0 },
		DropHut_Still_Outline = { "#5B87A6", true, Vector3.new(0.0001,2.2671,0.0055), Vector3.new(3.662,4.67,3.656), 0 },
	} },
	DripLamp = { group = "kit", hover = 0, parts = {
		DripLamp_Still_8FA0C9 = { "#8FA0C9", false, Vector3.new(-0.0004,1.7106,-0.3637), Vector3.new(0.679,3.67,1.404), 0 },
		DripLamp_Still_FFF0C4 = { "#FFF0C4", false, Vector3.new(0.0003,2.6025,-0.8806), Vector3.new(0.681,0.844,0.68), 0 },
		DripLamp_Still_Outline = { "#5F6E9C", true, Vector3.new(0.0003,1.7125,-0.442), Vector3.new(0.759,3.744,1.633), 0 },
	} },
	DyeVat = { group = "kit", hover = 0, parts = {
		DyeVat_Still_D9B48C = { "#D9B48C", false, Vector3.new(-0.0001,0.98,-0.0004), Vector3.new(3.223,1.96,3.224), 0 },
		DyeVat_Still_C59C75 = { "#C59C75", false, Vector3.new(0.0004,0.98,-0.0061), Vector3.new(3.224,1.96,3.164), 0 },
		DyeVat_Still_8FA0C9 = { "#8FA0C9", false, Vector3.new(-0.0019,0.95,-0.0017), Vector3.new(3.391,1.18,3.395), 0 },
		DyeVat_Still_F08FB0 = { "#F08FB0", false, Vector3.new(-0.0478,1.4351,-0.0192), Vector3.new(3.217,1.23,3.412), 0 },
		DyeVat_Still_Outline = { "#8A6A55", true, Vector3.new(-0.0053,1.0275,-0.0098), Vector3.new(3.469,2.125,3.5), 0 },
	} },
	Spool = { group = "kit", hover = 0, parts = {
		Spool_Still_E9CBA3 = { "#E9CBA3", false, Vector3.new(-0,1,0.0002), Vector3.new(3,2,3), 0 },
		Spool_Still_F08FB0 = { "#F08FB0", false, Vector3.new(0.0006,0.9967,-0.002), Vector3.new(2.494,1.594,2.491), 0 },
		Spool_Still_F9B37C = { "#F9B37C", false, Vector3.new(0.0004,0.664,-0.0023), Vector3.new(2.498,0.248,2.495), 0 },
		Spool_Still_FBE39A = { "#FBE39A", false, Vector3.new(0.0002,0.8963,-0.0004), Vector3.new(2.497,0.251,2.494), 0 },
		Spool_Still_9FDDB0 = { "#9FDDB0", false, Vector3.new(0.0007,1.1421,-0.001), Vector3.new(2.495,0.249,2.496), 0 },
		Spool_Still_8FCBF0 = { "#8FCBF0", false, Vector3.new(-0.3905,0.768,-0.0465), Vector3.new(3.281,1.472,2.587), 0 },
		Spool_Still_BBA6F0 = { "#BBA6F0", false, Vector3.new(-0.001,1.6301,0.0016), Vector3.new(2.498,0.268,2.497), 0 },
		Spool_Still_Outline = { "#8A6A55", true, Vector3.new(-0.2689,1.0012,0.001), Vector3.new(3.608,2.068,3.067), 0 },
	} },
	Bucket = { group = "kit", hover = 0, parts = {
		Bucket_Still_A9B8DC = { "#A9B8DC", false, Vector3.new(0.0004,0.9501,-0.0003), Vector3.new(2.817,1.9,2.817), 0 },
		Bucket_Still_C9D4EE = { "#C9D4EE", false, Vector3.new(-0.0007,1.8684,-0.0019), Vector3.new(2.984,0.157,2.995), 0 },
		Bucket_Still_7FD3C0 = { "#7FD3C0", false, Vector3.new(0.0425,1.3984,-0.0773), Vector3.new(2.793,1.223,2.874), 0 },
		Bucket_Still_8090B8 = { "#8090B8", false, Vector3.new(0.0042,2.8596,0.0001), Vector3.new(2.948,2.307,0.135), 0 },
		Bucket_Still_Outline = { "#66759F", true, Vector3.new(-0.003,2.01,-0.014), Vector3.new(3.067,4.088,3.091), 0 },
	} },
	Cushion = { group = "kit", hover = 0, parts = {
		Cushion_Still_FBFCFF = { "#FBFCFF", false, Vector3.new(0.0027,0.7569,-0.0027), Vector3.new(3.531,0.686,3.531), 0 },
		Cushion_Still_DDE7FA = { "#DDE7FA", false, Vector3.new(-0.0028,0.0395,0), Vector3.new(3.495,0.776,3.493), 0 },
		Cushion_Still_Outline = { "#A9B9DD", true, Vector3.new(0.0003,0.3794,-0.0002), Vector3.new(3.602,1.521,3.613), 0 },
	} },
	Crystals = { group = "kit", hover = 0, parts = {
		Crystals_Still_DDF4FF = { "#DDF4FF", false, Vector3.new(-0.2619,1.565,0), Vector3.new(1.612,3.019,1.237), 0 },
		Crystals_Still_C9BEF7 = { "#C9BEF7", false, Vector3.new(0.3019,0.9685,-0.2614), Vector3.new(1.548,1.842,1.582), 0 },
		Crystals_Still_B8C2DE = { "#B8C2DE", false, Vector3.new(-0.0108,0.0504,0.0011), Vector3.new(2.42,0.558,1.996), 0 },
		Crystals_Still_Outline = { "#8FA4D6", true, Vector3.new(-0.0107,1.4966,-0.0485), Vector3.new(2.501,3.526,2.149), 0 },
	} },
}
-- Edit mode. Workspace.RaftersImport holds the 20 inserted models, each root renamed to its name in DATA.
-- Critters go to Workspace.CritterShowcase (at the origin: move them into a new row), hiding spots to
-- ServerStorage.HidingSpots (the old six are left alone), scenery to ServerStorage.RaftersKit.
-- Pivot of each: its ground point, facing -Z.
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then f = Instance.new("Folder"); f.Name = name; f.Parent = parent end
	return f
end
local home = { critter = workspace.CritterShowcase, hide = folder(game.ServerStorage, "HidingSpots"), kit = folder(game.ServerStorage, "RaftersKit") }
local report = {}
for name, spec in DATA do
	local src = workspace.RaftersImport:FindFirstChild(name)
	if not src then table.insert(report, name .. ": not imported"); continue end
	local parts, found, n, a, b = spec.parts, {}, 0, Vector3.zero, Vector3.zero
	for _, d in src:GetDescendants() do
		if d:IsA("MeshPart") then
			assert(parts[d.Name], name .. ": unexpected mesh " .. d.Name)
			assert(not found[d.Name], name .. ": twice " .. d.Name)
			found[d.Name] = d; n += 1
			a += d.Position; b += parts[d.Name][3]
		end
	end
	for p in parts do assert(found[p], name .. ": missing " .. p) end
	a /= n; b /= n
	local best, bestErr = nil, math.huge
	for q = 0, 3 do
		local r, err = CFrame.Angles(0, q * math.pi / 2, 0), 0
		for p, d in found do err = math.max(err, (r * (d.Position - a) - (parts[p][3] - b)).Magnitude) end
		if err < bestErr then best, bestErr = r, err end
	end
	local model = Instance.new("Model"); model.Name = name
	local main, vol, sizeErr = nil, 0, 0
	for p, d in found do
		local c, info = d:Clone(), parts[p]
		for _, x in c:GetChildren() do x:Destroy() end
		c.CFrame = CFrame.new(info[3]) * (best * d.CFrame).Rotation
		c.Color = Color3.fromHex(info[1]); c.Material = Enum.Material.SmoothPlastic; c.TextureID = ""
		c.Transparency = info[5]
		c.Anchored = true; c.CanCollide = false; c.CanTouch = false; c.CanQuery = false
		c.CastShadow = not info[2] and not string.find(p, "_Tell"); c.DoubleSided = false
		local w = c.CFrame.Rotation * c.Size
		sizeErr = math.max(sizeErr, (Vector3.new(math.abs(w.X), math.abs(w.Y), math.abs(w.Z)) - info[4]).Magnitude)
		c.Parent = model
		local vv = c.Size.X * c.Size.Y * c.Size.Z
		local good = if spec.group == "critter" then p == name .. "_Body" else (string.find(p, "_Still_") ~= nil and not info[2])
		if good and vv > vol then main, vol = c, vv end
	end
	main.PivotOffset = main.CFrame:ToObjectSpace(CFrame.new())
	model.PrimaryPart = main
	local old = home[spec.group]:FindFirstChild(name)
	if old then old:Destroy() end
	model.Parent = home[spec.group]
	table.insert(report, string.format("%s: %d parts, place error %.4f, size error %.4f", name, n, bestErr, sizeErr))
end
return table.concat(report, "\n")
