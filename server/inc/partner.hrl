%%% @author 刘锋林
%%% @doc  伙伴头文件
%%%
%%% @end
%%% Created : 5. 五月 2018 9:47
%%%-------------------------------------------------------------------
-ifndef(PARTNER_H_H_).
-define(PARTNER_H_H_, 1).

-include("attr.hrl").
-include("package.hrl").
-include("common.hrl").

-define(PARTNER_BAG_VER, 2).
-define(PARTNER_VER, 7).
-define(partner_gemstone_ver, 1).       %% 伙伴宝石数据版本号
-define(gemstone_ver, 1).               %% 宝石数据版本号
-define(partner_skin_ver, 1).           %% 皮肤数据版本号

%% 常量
-define(partner_max_lev, partner_data:get_constant(hero_max_lev)).          %% 伙伴最大等级
-define(partner_max_star, partner_data:get_constant(hero_max_star)).        %% 伙伴最大星级
-define(partner_max_star_step, partner_data:get_constant(hero_max_star_step)). %% 伙伴最大星级阶数
-define(partner_max_break, partner_data:get_constant(break_max_times)).     %% 伙伴最大突破

-define(partner_open_enchant, partner_data:get_constant(refine_unlock)).    %% 精炼开启通关限制
-define(partner_open_star_up, partner_data:get_constant(unlock_1)).         %% 升星开启通关限制
-define(partner_open_skill, partner_data:get_constant(unlock_2)).           %% 技能开启通关限制
-define(partner_open_star, partner_data:get_constant(unlock_3)).            %% 星命开启通关限制

-define(partner_enchant_stone, 10102).          %% 精炼石Id
-define(partner_gemstone_id, partner_gemstone_data:get_constant(gem_fragments)).    %% 宝石升级材料id

-define(partner_lev_up_type_normal, 1).          %% 升级类型-普通升1级
-define(partner_lev_up_type_auto, 2).            %% 升级类型-一键升到最高级

-define(partner_init_id_male, partner_data:get_constant(hero_man)).          %% 初始伙伴id  男
-define(partner_init_id_woman, partner_data:get_constant(hero_woman)).             %% 初始伙伴id  女

%% 伙伴品质
-define(partner_quality_blue, 1).               %% 蓝色品质
-define(partner_quality_purple, 2).             %% 紫色品质
-define(partner_quality_yellow, 3).             %% 橙色品质

%% 伙伴稀有度
-define(partner_rare_type_A, 1).                % A
-define(partner_rare_type_S, 2).                % S
-define(partner_rare_type_SS, 3).               % SS

%% 神器类型
-define(partner_artifact_type_1, 1).            %% 神器1
-define(partner_artifact_type_2, 2).            %% 神器2

%% 伙伴下一阶段类型
-define(partner_next_star, 1).                  %% 下一星级
-define(partner_next_break, 2).                 %% 下一突破

%% 伙伴子评分
-define(partner_score_l, 1).                    %% 英雄等级
-define(partner_score_2, 2).                    %% 装备
-define(partner_score_3, 3).                    %% 英雄星级
-define(partner_score_4, 4).                    %% 英雄进阶
-define(partner_score_5, 5).                    %% 神器
-define(partner_score_6, 6).                    %% 工会技能
-define(partner_score_7, 7).                    %% 符文培养
-define(partner_score_all, [?partner_score_l, ?partner_score_2, ?partner_score_3, ?partner_score_4, ?partner_score_5, ?partner_score_6, ?partner_score_7]).                  %% 评分

%% 锁定类型
-define(partner_lock_type_1, 1).                %% 玩家手动锁定
-define(partner_lock_type_2, 2).                %% 英雄置换未保存锁定

%% 伙伴额外属性
-define(partner_ext_attr_guild_skill, 1).  %% 职业所属的联盟技能等级
-define(partner_ext_attr_halidom_step, 2). %% 阵营所属的圣物阶数
-define(partner_ext_attr_halidom_lev, 3).  %% 阵营所属的圣物等级
-define(partner_ext_attr_resonate_lev, 4).  %% 共鸣石碑等级
-define(partner_ext_attr_guild_break_attr, 5).  %% 职业所属的联盟突破属性
-define(partner_ext_attr_guild_break_skill, 6).  %% 职业所属的联盟突破技能

-define(partner_ext_use_skin, 5).   %% 皮肤
-define(partner_ext_resonate_lev, 11).   %% 共鸣前的等级
-define(partner_ext_attr_hit_rate, 111).   %% 命中
-define(parnter_ext_attr_dodge_rate, 112). %% 躲闪
-define(partner_ext_attr_tenacity, 117).   %% 抗暴
-define(parnter_ext_attr_dam, 121).        %% 伤害加成
-define(partner_ext_attr_res, 122).        %% 免伤
-define(parnter_ext_attr_cure, 123).       %% 治疗
-define(parnter_ext_attr_be_cure, 124).    %% 被治疗
-define(partner_ext_attr_dam_p, 125).      %% 物伤
-define(partner_ext_attr_dam_s, 126).      %% 法伤
-define(partner_ext_attr_res_p, 127).      %% 物免
-define(partner_ext_attr_res_s, 128).      %% 法免

%% 伙伴皮肤额外数据
-define(partner_skin_ext_is_send, 1).      %% 当前皮肤是否已发生过期提醒邮件

%% 伙伴数据
-record(partner, {
    ver = ?PARTNER_VER  :: non_neg_integer()
    ,id = 0             :: non_neg_integer()    %% 伙伴ID
    ,bid = 0            :: non_neg_integer()    %% 基础ID
    ,type = 0           :: non_neg_integer()    %% 职业类型
    ,career =0
    ,is_lock = []       :: list()               %% 锁定
    ,pos_type = 0       :: non_neg_integer()    %% 上阵类型
    ,camp_type = 0       :: non_neg_integer()    %% 阵营
    ,rare_type = 0      :: non_neg_integer()    %% 稀有度
    ,lev = 0            :: non_neg_integer()    %% 等级
    ,quality = 0        :: non_neg_integer()    %% 品质
    ,exp = 0            :: non_neg_integer()    %% 经验
    ,name = <<>>        :: bitstring()          %% 名称
    ,star = 1           :: non_neg_integer()    %% 星级
    ,star_step = 0      :: non_neg_integer()    %% 星级的阶段
    ,step_attr = []     %% 星级阶段属性
    ,break_lev = 0      :: non_neg_integer()    %% 突破等级
    ,break_attr = []         :: list()              %% 突破属性
    ,power = 0          :: non_neg_integer()    %% 伙伴战力
    ,base_attr          :: #attr{}              %% 基本属性 = 初始属性 + 等级成长加成
    ,group_attr = []    %% 每级属性成长
    ,all_attr           :: #attr{}              %% 总属性
    ,skills = []        :: [non_neg_integer()]  %% 天赋技能，包括主动和被动
    ,break_skills = []   :: [{non_neg_integer(), non_neg_integer()}] %% 突破开启的被动技能
    ,set_skills = []    :: [non_neg_integer()]  %% 额外附加技能，包括套装技能,神器技能
    ,eqm = []                %% [#item{}]
    ,hidden_skills = [] %% 隐藏的技能,有效，但是不显示出来
    ,artifacts = []     %% 神器
    ,fetter = []    %% 羁绊的星命
    ,fetter_attr = []   %% 星命加成的总属性
    ,fetter_power = 0   %% 星命加成的战力 @todo 2019.8.2修改用于存放过期时间
    ,score_lists = []   %% 评分
    ,gemstones = []     %% 宝石 [#partner_gemstone{}]
    ,awaken_count = 0   %% 觉醒次数
    ,awaken_skills = []     %% 觉醒技能
    ,add_star = 0     %% 获得时的星数
    ,dower_skill = []     %% 天赋技能
    ,holy_eqm = []        %% 神装首饰
    ,use_skin = 0         %% 使用中的皮肤
    ,end_time = 0         %% 赋能英雄过期时间
    ,resonate_lev = 0          %% 共鸣前的等级（不为0则代表共鸣英雄）
    ,resonate_break_lev = 0    %% 共鸣前的突破等级（不能用来判断是否共鸣英雄）
}).

%% 伙伴皮肤数据
-record(partner_skin, {
    ver = ?partner_skin_ver
    ,id = 0                     :: non_neg_integer()                        %% 皮肤bid
    ,end_time = 0               :: non_neg_integer()                        %% 皮肤到期时间
    ,ext = []                   :: list()                                   %% 杂项
}).

%% 伙伴助阵数据
-record(gemstone, {
    ver = ?gemstone_ver
    ,pos = 0                     :: non_neg_integer()                        %% 宝石孔序号
    ,bid = 0                     :: non_neg_integer()                        %% 镶嵌的宝石bid
}).

%% 伙伴宝石数据
-record(partner_gemstone, {
    ver = ?partner_gemstone_ver
    ,type = 0                 :: non_neg_integer()                        %% 装备部位
    ,gemstones = []           :: [#gemstone{}]                           %% 宝石信息
}).

%% 伙伴助阵数据
-record(partner_field, {
    lev = 1                 :: non_neg_integer()                        %% 等级
    ,fields = []            :: [{non_neg_integer(), non_neg_integer()}] %% 助阵伙伴
}).

%% 玩家数据
-record(partner_bag, {
    ver = -1                  :: non_neg_integer()                      %% 版本号
    ,type = 0                 :: non_neg_integer()                      %% 排序方式
    ,num = 0                  :: non_neg_integer()                      %% 保存数量
    ,buy_num = 0              :: non_neg_integer()                      %% 已激活数量次数
    ,partner_list = []        :: [#partner{}]                        %% 伙伴列表
    ,partner_had = []         :: [{non_neg_integer(), non_neg_integer(), non_neg_integer()}] %% {拥有过的伙伴id, 0(未设置)|1(喜欢), 评论次数}
    ,comment_likes = []       :: [{non_neg_integer(), non_neg_integer()}] %% 评论信息{comment_id, is_like}
    ,partner_field = []       :: #partner_field{}                     %% 伙伴助阵信息{comment_id, is_like}
    ,partner_star_lev = 0     :: non_neg_integer()                      %% 当前图书馆加成等级
    ,max_star = 0             :: non_neg_integer()                      %% 历史最高星数
    ,partner_decomposes = []   :: non_neg_integer()                      %% 分解过的英雄
    ,partner_skins = []       :: list()                                 %% 已获得的伙伴皮肤
}).

%% 伙伴评论数据
-record(partner_comment, {
    comment_id = 0                          %% 评论id
    ,partner_id = 0                         %% 伙伴id
    ,account = <<>>                         %% 账号
    ,rid = 0                                %% 评论玩家id
    ,sid = <<>>                             %% 评论玩家服务器id
    ,name = <<>>                            %% 评论玩家名
    ,post_time = 0                          %% 评论时间
    ,msg = <<>>                             %% 评论内容
    ,like_num = 0                           %% 点赞数
    ,no_like_num = 0                        %% 点踩数
    }).

%% 伙伴评论协议数据
-record(partner_comment_p, {
    comment_id = 0
    ,name = <<>>
    ,msg = <<>>
    ,like_num = 0
    ,no_like_num = 0
    ,is_like = 0
}).

%% 伙伴基础数值
-record(partner_base_data,{
    bid
    ,name
    ,type
    ,rare_type
    ,init_star = 0
    ,show_star = 0
    ,init_lev = 1
    ,pos_type = 0
    ,camp_type = 0
    ,break_lev = 0
    ,recruit_type = 0
    ,skills = []
    ,addition_skill = 0
    ,addition_skill2 = 0
    ,skill_order = []
    ,ai = 0
    ,awake_items = []
    ,awake_attr = []
    ,awake_skill = none
    ,init_power = 0
    ,add_power = 0
    ,leader_skill = 0
    ,chips_num = 0
    ,chips_id = 0
    ,hidden_skills = []
    ,init_star5_num = 0
    ,hook_skills = []
    ,compose_expend = []
    ,can_use_direct_item = 0
    ,awaken_info = []
    ,break_id = 0
    ,other_skills = []
    ,item_id = 0
}).

%% 等级属性加成
-record(partner_lev_data, {
    add_hp = 1000
    ,add_atk = 1000
    ,add_def = 1000
    ,add_speed = 1000
}).

-record(partner_base_p, {
    partner_id
    ,bid
    ,lev
    ,star
    ,star_step
    ,quality
    ,break_lev
    ,power
    ,skills
    ,add_star
    ,is_lock
    ,use_skin = 0
    ,end_time = 0
    ,resonate_lev = 0
    ,resonate_break_lev = 0
}).

-record(group_attr, {
    atk = 0
    ,hp_max = 0
    ,def = 0
    ,speed = 0
}).

-endif.
