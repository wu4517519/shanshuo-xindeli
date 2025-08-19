Config = Config or {} 
Config.SkillData = Config.SkillData or {}

-- -------------------unit_start-------------------
Config.SkillData.data_get_effect = function(key)
	return Config.SkillData1.data_get_effect(key) or Config.SkillData2.data_get_effect(key) or Config.SkillData3.data_get_effect(key) or Config.SkillData4.data_get_effect(key) or Config.SkillData5.data_get_effect(key) or Config.SkillData6.data_get_effect(key)
end

Config.SkillData.data_get_skill = function(key)
	return Config.SkillData1.data_get_skill(key) or Config.SkillData2.data_get_skill(key) or Config.SkillData3.data_get_skill(key) or Config.SkillData4.data_get_skill(key) or Config.SkillData5.data_get_skill(key) or Config.SkillData6.data_get_skill(key)
end

Config.SkillData.data_get_skill_group = function(key)
	return Config.SkillData1.data_get_skill_group(key) or Config.SkillData2.data_get_skill_group(key) or Config.SkillData3.data_get_skill_group(key) or Config.SkillData4.data_get_skill_group(key) or Config.SkillData5.data_get_skill_group(key) or Config.SkillData6.data_get_skill_group(key)
end

{{get_act_data}}
{{get_effect_data}}
{{get_buff}}
{{get_shake_data}}
{{get_model_data}}

