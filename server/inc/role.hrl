%% ---------------------------------------
%% 角色相关数据结构
%% @author whjing2012
%% @end
%% ---------------------------------------
%% 机器人测试
-define(is_robot_test, false).
-define(ROLE_VER, 78).  %% 角色版本

%% 角色状态
-define(status_normal, 0).              %% 正常
-define(status_combat, 1).              %% 战斗
-define(status_die, 2).                 %% 死亡
-define(status_drama, 3).               %% 剧情中

-define(role_name_max_len, 12).          %% 名字长度限制
-define(role_name_min_len, 4).           %% 名字长度限制


%% 账号类型(capacity字段
-define(capacity_player, 0).            %% 玩家
-define(capacity_gm, 1).                %% GM
-define(capacity_instructor, 2).        %% 新手指导员

%% 职业类型最大/小值，用作比较
-define(career_min, ?career_normal).
-define(career_max, ?career_normal).

%% 兼容西游以前的职业类型
-define(career_normal, 0).              %% 任意职业

%% 玩家是否在线
-define(role_offline, 0).             %% 离线
-define(role_online, 1).              %% 在线

%% 玩家性别
-define(sex_female, 0).              %% 女性
-define(sex_male, 1).                %% 男性
-define(sex_unknown, 2).             %% 不限

%% 角色性别最大/小值，用作比较
-define(sex_max, ?sex_unknown).
-define(sex_min, ?sex_male).

-define(base_user_defined_face_id, 10000).              %% 自定义face_id的起始值

-define(event_normal, 0).           %% 正常状态

%% 角色荣誉
-define(role_honor_power, 1).               %% 战力荣誉
-define(role_honor_dungeon, 2).             %% 副本通关荣誉
-define(role_honor_arena, 3).               %% 竞技荣誉
-define(role_honor_partner_num, 4).         %% 伙伴荣誉
-define(role_honor_star_tower, 5).          %% 试炼塔

%% 膜拜类型
-define(role_worship_type_normal, 0).      %% 普通常规
-define(role_worship_type_zs_war, 1).      %% 众神战场
-define(role_worship_type_guild_dun, 2).   %% 联盟副本
-define(role_worship_type_sky_ladder, 3).   %% 跨服天梯
-define(role_worship_type_arena_cluster, 4).   %% 跨服竞技场
-define(role_worship_type_home, 5).   %% 家园点赞
-define(role_worship_type_cluster_champion, 6).   %% 周冠军赛
-define(role_worship_type_cluster_monopoly_dungeons, 7).   %% 圣夜奇境boss
-define(role_worship_type_peak_champion, 8).   %% 巅峰冠军赛

%% 玩家最高等级限制
-define(max_lev, role_career_data:get_const(max_lev)).

-record(role,
{
    ver = ?ROLE_VER          %% 角色版本
    ,id = {0, <<>>}          %% 角色ID，格式:{Rid, SrvId}，主键
    ,need_sync = 0           %% 是否需要同步到数据库
    ,loop_counter = 0
    ,type = robot             %% 类型 role | robot
      %% 系统中基础属性（这类不会持久化，一般这里不能再放属性
    , pid                    %% 进程pid
    , link                   %% 连接属性link()
    , reg_ip                 %% 注册ip
    , reg_time = 0           %% 注册时间
    , trigger = {1, []}      :: {pos_integer(), [tuple()]}
    , status = ?status_normal%% 角色状态
    , s_event = ?event_normal %% 角色事件
    , s_event_pid            %% 角色事件PID
    , combat_pid = 0         %% 战斗进程pid
    , combat_replay_pid = 0  %% 战斗录像pid
    , combat_type_list = []  %% 战斗类型
    , ui_combat_type = 0     %% 当前UI战斗类型
    , play_speed = 1              %% 战斗播放速度
    , is_in_backstage = false     %% 是否在后台
    , is_auto                = 0               %% 是否自动战斗
    , is_gain = 0            %% 是否有role_gain操作
    , is_ready                  %% 客户端是否准备好(是否已经发过了10300)
    , is_online = 0          %% 系统用

    %% 客户端相关数据信息
    , device_type = <<>>     %% 设备类型
    , getui_cid = <<>>       %% 个推cid
    , channel = <<>>         %% 渠道
    , reg_channel = <<>>     %% 注册渠道
    , idfa = <<>>            %% IDFA
    , reg_idfa = <<>>        %% 注册IDFA
    , device_id = <<>>       %% 设备id
    , reg_device_id = <<>>   %% 注册设备id
    , os_name = <<>>         %% 系统
    , reg_os_name = <<>>     %% 注册系统
    , app_name = <<>>        %% APP应用名
    , reg_app_name = <<>>    %% 注册APP应用名
    , package_name = <<>>    %% 包名
    , reg_package_name = <<>>%% 注册包名
    , package_ver = <<>>     %% 包版本
    , reg_package_ver = <<>> %% 注册包版本
    , os_ver = <<>>          %% 系统版本
    , carrier_name = <<>>    %% 运营商
    , net_type = <<>>        %% 网络类型
    , resolution = <<>>      %% 分辨率

      %% 游戏角色基础数据（数据库字段1对1持久化
    , platform = <<>>        %% 平台标志(创建角色的时候固定,后面不会改变)
    , zone_id = 0             :: non_neg_integer() %% 平台标识
    , account = <<>>         %% 帐号
    , name = <<>>            %% 角色名
    , s_name = 0             %% 起名标识(0:未能起名 1:需要起名 2:已起名)
    , career = 0             %% 职业
    , lev = 1                %% 等级
    , uplev_time = 0         %% 最后升级时间
    , sex = 0                %% 0男 1女
    , face_id = 0            %% 头像
    , face_list = []         %% 激活的头像列表 [Id, ...]
    , hp = 0                 %% 气血
    , mspd = 25              %% 移动速度
    , power = 0              %% 个人战斗力
    , max_power = 0          %% 历史个人最高战力
    , max_power_time = 0     %% 历史战力重置时间
    , arena_power = 0        %% 竞技场个人战斗力
    , arena_max_power = 0    %% 竞技场历史个人最高战力
    , arena_max_power_time = 0     %% 历史战力重置时间
    , banned_time = 0        %% 禁言超时时间戳 0为不禁言 数字为禁言超时的时间
    , interdict_time = 0     %% 封号超时时间戳 0为不封号 数字为封号超时的时间
    , capacity = 0           %% 账号职责 0玩家|1GM|2新手指导员
    , identity = <<>>        %% 身份证号
    , data_lock = 0          %% 角色数据状态
    , timer                  %% 角色定时器
    , item_next_id = 1       %% 唯一ID生成
    , signature = <<>>       %% 个性签名
    , city = 0               %% 国籍

      %% 功能类 （1对N
    , assets                 %% 收益类assets()
    , pos                    %% 场景信息pos()
    , game_set               %% 游戏设置
    %% 外观效果，包括称号、+12特效、变身、特殊装饰等信息
    , s_looks = []               :: [{non_neg_integer(), non_neg_integer(), non_neg_integer(), bitstring()}]
    %% 数据结构为[{外观类型, 子类型, 值, 串}]
                                    %% 注意:外观数据只是显示效果，服务端关键的业务逻辑不能依赖此数据
                                    %% 可有多个称号同时存在，比如结婚、结拜、自选称号等
      %% 扩展字段
    , login                     %% login()
    , misc                      %% 角色缓存数据，不持久化处理 #role_cache{}

    , guild_bag                 %% 帮会数据背包
    , surface_bag              %% 头像框数据
    , partner_bag              %% 伙伴背包

    %% 功能类
    , m_look                    %% 当前外观ID
    , m_charge                 %% 充值信息 #m_charge{}
    , m_vip                    %% VIP，#m_vip{}
    , m_var                    %% 角色变量
    , m_quest                  %% 任务 #m_quest{}
    , m_drama                  %% 剧情 #m_drama{}
    , m_friend                 %% 好友信息
    , m_mail = []              %% 邮件系统
    , m_formation              %% 阵法
    , m_arena                  %% 竞技场#m_arena{}
    , m_feat                   %% 成就#m_feat{]
    , m_checkin                %% 签到#m_checkin{}
    , m_exchange               %% 神秘商店数据#m_exchange{}
    , m_buff
    , m_avatar                 %% 头像框
    , m_say                    %% 聊天
    , m_dungeon                %% 副本
    , m_boss                   %% BOSS
    , m_recruit                %% 伙伴召唤
    , m_honor                  %% 称号
    , m_adventure              %% 冒险信息
    , m_lev_gift               %% 等级礼包
    , m_power_gift             %% 战力礼包
    , m_star                   %% 星命
    , m_star_tower             %% 星命塔
    , m_market_silver          %% 银币仙市 #m_market_silver{}
    , m_wish                   %% 神格许愿
    , m_login_days             %% 七天登录
    , m_month_card             %% 月卡
    , m_guild_dun              %% 联盟副本
    , m_star_divination        %% 占卜
    , m_guild_skill            %% 联盟技能
    , m_media_card_type = []   %% 已领取的媒体卡类型
    , m_endless                %% 无尽试炼
    , m_dial                   %% 轮盘活动
    , m_days_ranks             %% 七天排行
    , m_escort                 %% 护送
    , m_dun_stone              %% 宝石副本
    , m_hallows                %% 圣器
    , m_day_goals              %% 七日目标
    , m_guild_quest            %% 联盟任务
    , m_recruit_award          %% 召唤福利
    , m_sky_ladder             %% 天梯赛
    , m_convert                %% 转换处理
    , m_shipping               %% 远航
    , m_expedition             %% 远征
    , m_star_gift              %% 星级礼包
    , holiday_assets = []      %% 活动资产
    , m_privilege              %% 特权礼包
    , m_month_fund             %% 月基金
    , m_lanterm_festival       %% 元宵灯会
    , m_lanterm_adventure      %% 元宵冒险
    , m_invite_code            %% 邀请码信息
    , misc_ext                 %% 附加信息(不是十分重要的杂项数据)
    , m_arena_elite            %% 精英赛
    , arena_elite_power = 0    %% 精英赛历史个人最高战力
    , arena_elite_power_time = 0  %% 精英赛历史战力重置时间
    , m_element_temple         %% 元素神殿
    , m_halidom                %% 圣物信息
    , m_holiday_dial           %% 活动转盘数据
    , arena_elite_max_star = 0 %% 精英赛历史最高星数
    , m_break_egg              %% 砸蛋
    , m_welfare                %% 萌新福利活动
    , m_dun_heaven             %% 神装副本
    , m_holiday_boss           %% 活动boss
    , m_war_order              %% 战令活动
    , m_holiday_holy           %% 神装商店
    , m_week_card              %% 周卡
    , m_holy_eqm_set           %% 神装管理
    , m_arena_cluster          %% 跨服竞技场
    , m_holiday_snatch         %% 勇者夺宝
    , m_holiday_accumulate     %% 新积天豪礼
    , m_room                   %% 个人空间信息
    , m_room_feat              %% 个人空间成就
    , m_holiday_boss_new       %% 试炼之境活动BOSS
    , m_holiday_return_feat    %% 回归任务
    , m_holiday_return_sign    %% 回归签到
    , m_holiday_return         %% 回归基础
    , m_room_grow              %% 个人空间成长之路
    , m_lanterm_adventure1      %% 元宵冒险1
    , m_lanterm_adventure2      %% 元宵冒险2
    , m_lanterm_adventure3      %% 元宵冒险3
    , m_home                    %% 家园
    , m_home_pet                %% 萌宠出行()
    , pet_bag                   %% 宠物背包
    , backdrop_id = 0           %% 使用中的空间背景
    , backdrop_list = []        %% 获得的空间背景列表
    , m_holiday_predict         %% 预言召唤-松果宝藏
    , m_holiday_personal_gift         %% 个人推送礼包
    , m_resonate                %% 石碑
    , m_resonate_extract        %% 共鸣石碑提炼

    , m_sprite_hatch            %% 精灵孵化
    , m_sprite_tree            %% 精灵古树
    , m_holiday_term_begins    %% 开学副本
    , m_holiday_petard          %% 花火大会
    , m_encounter               %%奇遇冒险
    , m_holiday_merge_goal      %% 合服目标
    , m_arena_team              %% 组队竞技场
    , m_monopoly_maps           %% 大富翁
    , m_training_camp           %%新手训练营
    , m_weekly           %% 周报
    , m_arena_peak_champion              %% 巅峰冠军赛
    , m_arena_elite_war_order              %% 段位赛特殊战令
    , m_holiday_fire_gift              %% 成长自选商城
    , m_holiday_personal_fire_gift     %% 个推触发礼包
    , m_secret_dun              %% 位面
    , m_holiday_return_new              %% 新版回归活动
    , m_holiday_charge_rebate              %% 元旦充值返利
    , m_holiday_charge_reset              %% 新春限购重置
    , m_holiday_optional_lottery              %% 多轮自选不放回抽奖
    , m_holiday_lucky_dog                  %% 新春锦鲤
    , m_holiday_nian                      %%年兽
    , m_holiday_time_award              %% 定时领奖
    , m_holiday_valentines              %% 情人节大作战
    , m_planes                          %%位面改版
    , m_planes_war_order                %%位面战令
    , m_new_war_order                   %% 新版战令活动（个人时间）
    , m_face                            %% 自定义头像应用
    , m_subscriber                      %% 订阅特权
    , m_holiday_dime                    %% 战力飞升礼包
    , m_holiday_valentine_boss            %%情人节Boss
    , m_personal_push                   %% 个推仓检礼包
    , m_holiday_new_week_card                   %% 开服周卡
    , m_holiday_arena_team                   %% 活动组队竞技场
    , m_holiday_practise_tower            %%英灵武神殿
    %% ---------------------------
    %% 物品包裹
    %% ---------------------------
    , p_bag                       %% 背包数据 #package{}
    , p_eqm                       %% 个人装备 #package{}
    , p_home                      %% 家园背包 #package{}
}).

%% 角色离线机器人数据
-record(role_robot, {
    id = {0, <<>>}     %% 角色ID
    ,account = <<>>    %% 账号
    ,platform = <<>>   %% 平台标志
    ,zone_id = 0       %% 平台标识
    ,channel = <<>>    %% 渠道
    ,name = <<>>       %% 角色名
    ,gid = {0, <<>>}   %% 联盟ID
    ,gname = <<>>      %% 联盟名
    ,lev = 0           %% 等级
    ,power = 0         %% 战力
    ,sex = 0           %% 性别
    ,career = 0        %% 职业
    ,face_id = 0       %% 头像
    ,face_file = <<>>  %% 头像文件
    ,face_update_time = 0 %% 头像更新时间
    ,avatar_bid = 0    %% 头像框
    ,avatar_frames = []  %% 头像框列表
    ,say_frames = [] %% 聊天框列表
    ,vip_lev = 0       %% VIP等级
    ,pos_info = []     %% 布阵伙伴ID
    ,partners = []     %% 伙伴 第一个为主伙伴
    ,m_formation = []  %% 阵法
    ,sign = <<>>       %% 签名
    ,city = 0          %% 国籍
    ,max_dun_id = 0    %% 最大通关关卡
    ,m_star            %% 星命
    ,auto_pk = 0       %% 自动PK状态
    ,m_hallows         %% 圣物
    ,max_star_tower = 0 %% 最大试炼塔
    ,elite_lev = 0     %% 精英赛段位
    ,is_show_vip = 0   %% 是否显示VIP等级

    ,arena_elite_defens = [] %% 精英赛布阵数据
    ,m_halidom         %% 圣物
    ,m_guild_skill     %% 联盟技能
    ,arena_elite_manifesto = [] %% 精英赛宣言
    ,arena_cluster_formation = []  %% 跨服竞技场防守阵容

    ,city_id = 0       %% 个人空间的城市id

    ,honor = 0       %% 使用中的称号
    ,honor_badges = []       %% 已激活的荣誉徽章
    ,honor_point = 0        %% 荣誉徽章点数
    ,use_badges = []        %% 使用中的荣誉徽章
    ,fanse_list = []        %% 粉丝ID
    ,grow_info = []         %% 成长之路
    ,room_bbs_set = 1       %% 留言板留言权限
    ,backdrop_id = 0        %% 空间背景id
    ,is_open_home = 0       %% 是否开启家园
    ,soft = 0               %% 家园舒适度
    ,max_power = 0          %% 历史最大战力
    ,m_resonate_lev = 0     %% 共鸣石碑等级
    ,m_sprite_tree          %% 精灵古树
    ,m_arena_peak_champion  %% 巅峰冠军数据
    ,look_id = 0            %% 形象Id
    ,holiday_nian_face = [] %%年兽活动表情
}).

%% 地图中的角色信息
-record(map_role, {
        %% 角色进程ID(在此用作主键)
        pid                 :: undefined | pid()
        %% 角色ID
        ,rid = 0            :: non_neg_integer()
        %% 平台标识
        ,srv_id = <<>>      :: bitstring()
        %% 角色名称
        ,name = <<>>        :: bitstring()
        %% 连接器PID
        ,conn_pid           :: undefined | pid()
        %% 当前所在地图ID
        ,map = 0            :: non_neg_integer()
        %% 所在地图层
        ,grid_pid           :: pid()
        %% 移动速度
        ,speed = 1          :: pos_integer()
        %% 当前X坐标
        ,x = 0              :: non_neg_integer()
        %% 当前Y坐标
        ,y = 0              :: non_neg_integer()
        %% 角色朝向
        ,dir = 0            :: non_neg_integer()
        %% 所在网格X坐标
        ,gx = 0             :: non_neg_integer()
        %% 所在网格Y坐标
        ,gy = 0             :: non_neg_integer()

        %% 角色状态
        ,status = 0         :: non_neg_integer()
        ,event = 0          :: non_neg_integer()

        %% 特殊标识
        ,label = 0          :: 0..2
        %% 等级
        ,lev = 1            :: pos_integer()
        %% 性别
        ,sex = 0            :: 0..2
        %% 职业
        ,career = 0         :: non_neg_integer()
        %% 头像
        ,face = 1           :: pos_integer()
        %% 战力
        ,fc = 0             :: non_neg_integer()
        %% 头像框
        ,avatar = 0         :: non_neg_integer()

        %% 外观效果
        ,looks = []         :: list()

    }
).
