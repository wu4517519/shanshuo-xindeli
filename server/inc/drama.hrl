%%%-------------------------------------------------------------------
%%% @author liwl <loptimus2510@gmail.com>
%%% @copyright (C) 2016, liwl
%%% @doc
%%% 剧情
%%% @end
%%% Created : 21 Dec 2016 by liwl <loptimus2510@gmail.com>
%%%-------------------------------------------------------------------

%% 剧情数据版本号
-define(drama_ver, 1).

-define(drama_type_npc, 1).   %% 单位
-define(drama_type_mon, 2).   %% 怪物
-define(drama_type_elem, 3).  %% 元素

%% 剧情掉线处理方式
-define(drama_offline_pass, 1). %% 直接跳过整个剧情
-define(drama_offline_back, 2). %% 上线回到第一步

%% 需要战斗中处理的剧情事件列表
-define(drama_combat_label, evt_combat_drama).

-record(m_drama, {
            ver = ?drama_ver
            %% 已播放列表[DramaId,..]
            , finished = []          :: [pos_integer()]
            %% 正在播放的剧情列表[DramaId]
            , play_list = []         :: [pos_integer()]
            %% 正在监听和播放的剧情列表 多个剧情同时触发时 按顺序先后逐个播放[#drama{}]
            , do_list = []           :: [tuple()]
            %% 战斗中进行的剧情列表
            , combat_list = []       :: [tuple()]
            %% 单位列表
            , obj_list = []
            %% 当前播放引导
            , guide_list = []       :: [pos_integer()]
            %% 已播放引导
            , finish_guide = []     :: list()
           }
       ).

%% 剧情进度
-record(drama, {
            %% ID
            id = 0
            %% 当前动作执行进度
            , act_idx = 0
            %% 触发次数
            , num = 0
           }
       ).

%% 剧情数据配置结构
-record(drama_data, {
            %% 剧情id
            bid = 0
            %% 剧情名称
            , name = <<>>
            %% 开放等级
            , lev = 0
            %% 是否开启
            , is_open = 0
            %% 是否可跳过
            , is_skip = 0
            %% 最大触发次数 0:表示不限制
            , num = 1
            %% 触发事件
            , event
            %% 剧情播放条件
            , act_cond = []
            %% 剧情播放动作
            , act = []
            %% 其它条件
            , condition = []
            %% 掉线处理方式
            , offline = ?drama_offline_pass
           }
       ).

%% 剧情单位
-record(drama_obj,
        {
            %% 剧情单位Id
            id = 0
            %% 单位名称
            , name = <<>>    :: binary()
            %% 单位ID
            , base_id = 0    :: non_neg_integer()
            %% 类型
            , type = 0       :: non_neg_integer()
            %% 单位辅助类型
            , minor_type = 0
            %% 地图基础ID
            , map_bid = 0    :: non_neg_integer()
            %% X坐标
            , x = 0          :: non_neg_integer()
            %% Y坐标
            , y = 0          :: non_neg_integer()
            %% 朝向
            , dir = 0        :: non_neg_integer()
            %% 动作类型
            , act_type = ""    :: bitstring()
            %% 外观效果
            , looks = []         :: [tuple()]
            %% 状态(0:正常状态, 1:跟随中)
            , status = 0         :: non_neg_integer()
            %% 任务ID(>0为任务创建的, 任务结束即删除)
            , quest_id = 0       :: non_neg_integer()
            %% 任务进度编号
            , quest_prog_id = 0       :: non_neg_integer()
            %% 性别
            , sex = 0         :: non_neg_integer()
            %% 职业
            , career = 0       :: non_neg_integer()
        }
       ).

%% 剧情播放动作
-record(drama_play,
        {
            %% 动作编号
            id = 0          :: non_neg_integer()
            %% 动作类型
            , act_type = 0   :: non_neg_integer()
            %% 动作标志
            , label = act    :: atom()
            %% 单位ID
            , base_id = 0    :: non_neg_integer()
            %% 地图基础ID
            , map_bid = 0    :: non_neg_integer()
            %% X坐标
            , x = 0          :: non_neg_integer()
            %% Y坐标
            , y = 0          :: non_neg_integer()
            %% 类型
            , type = 0       :: non_neg_integer()
            %% 数值
            , val = 0        :: non_neg_integer()
            %% 名称
            , name = <<>>    :: binary()
            %% 描述
            , desc = <<>>    :: binary()
        }
       ).

%% 单位创建结构
-record(drama_quest_unit,
        {
            %% 创建标签
            label
            %% 剧情单位Id
            , id = 0
            %% 单位BaseId
            , base_id = 0
            %% 单位类型
            , type = 0
            %% 位置
            , pos
            %% 朝向
            , dir
            %% 动作类型
            , act_type
            %% 是否位置随机
            , is_rand_pos = 0   :: 0|1
        }
       ).
