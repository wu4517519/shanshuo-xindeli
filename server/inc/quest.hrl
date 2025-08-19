%%----------------------------------------------------
%% 任务相关数据结构定义
%%
%% @author yeahoo2000@gmail.com
%%----------------------------------------------------

%% 什么是任务系统？
%% 个人理解任务系统是一个目标提示窗口，最主要的作用是设定目标并引导玩家行为。

%% 任务发布方式(出于体感上的考虑，建议所有的任务发布都需要设定发布者，NPC、玩家或助手)
%% * 系统(助手)发布的常规任务
%% * 普通NPC发布的常规任务
%% * 特殊NPC发布的有限数量的悬賞任务
%% * 地区声望任务(当玩家在某个地区的声望达到一定时某些NPC会发布特别任务)
%% * 玩家发布的雇佣任务

%% 任务如何出现？(任务刷新点)
%% * 登录时
%% * 等级达到要求(升级时)
%% * 当某个任务完成时(可能依赖的任务已经满足条件)
%%
%% 以下功能可能会带来较高的性能消耗
%% * 进入了某个地点
%% * 击杀了某个怪物
%% * 赢得了某场特别的战斗
%% * 获得了某个称号
%% * 将装备强化到了某个级别
%% * 战力达到了某个级别

%% 任务系统如何运作?
%% * 任务配置数据经过系统过滤后，显示可接任务到任务面板
%% * 接受任务时进行条件检查，然后处理损益配置和执行接受时特殊动作，以上处理都成功时: 生成已接任务、初始化任务进度、注册相关的事件触发器
%% * 等待相关的事件触发器更新任务进度，直到某个任务的进度全部完成则标记任务状态为"可提交"
%% * 提交任务时发放任务奖励，成功后则执行提交时特殊动作，然后将该任务从已接任务中删除
-define(QUEST_VER, 1).  %% 任务数据版本

%% 任务分类
-define(quest_none, 0).             %% 无分类
-define(quest_main, 1).             %% 主线任务
-define(quest_side, 2).             %% 支线任务
-define(quest_daily, 3).            %% 日常任务
-define(quest_war_order_daily, 4).  %% 战令每日任务
-define(quest_war_order_week, 5).   %% 战令每周任务
-define(quest_war_order_period, 6). %% 战令周期任务
-define(quest_new_war_order_daily, 7).  %% 新战令每日任务
-define(quest_new_war_order_week, 8).   %% 新战令每周任务
-define(quest_ios_mark, 9).             %% ios评分任务

%% 任务完成状态
-define(quest_status_false, 0).                %% 未完成
-define(quest_status_true, 1).                 %% 已完成
-define(quest_status_reward, 2).               %% 已领取
-define(quest_status_overdue, 3).              %% 已过期

%% 提交任务类型
-define(quest_commit_type_auto, 2).             % 自动提交

%% 任务层级
-define(quest_layer_main_1, 1).                 % 主线一级
-define(quest_layer_main_2, 2).                 % 主线二级

%% 只能提交一次的任务类型
-define(commit_once, [?quest_main, ?quest_side]).

%% 进度额外数据
-define(is_hide, 101).

%% 任务配置数据
-record(quest_data, {
        %% 编号
        id = 1                      :: pos_integer()
        %% 任务类型
        ,type = ?quest_main         :: pos_integer()
        %% 任务名
        ,name = <<>>                  :: binary()
        %% 阶段
        ,phase = 0                  :: non_neg_integer()
        %% 是否可放弃
        ,can_giveup = 0             :: 0..1

        %% --- 任务显示控制 ---
        %% 等级需求
        ,lev = 1                    :: pos_integer()
        %% 最大等级 0:无限制
        ,max_lev = 0                :: non_neg_integer()
        %% 职业需求
        ,career = 0                :: 0..4
        %% 前置任务需求，列表时表示只需要满足其中一个条件即可
        ,pre_quest                  :: undefined | non_neg_integer() | [non_neg_integer()]
        %% 后置任务需求
        ,suffix_quest = 0           :: non_neg_integer()
        %% --- ----------------

        %%------------------------------------
        %% 任务时间控制
        %% 可接受开始时间
        ,start_time = 0             :: tuple() | non_neg_integer() | undefined
        %% 可接受结束时间
        ,end_time = 0               :: tuple() | non_neg_integer() | undefined

        %% 接受条件
        ,condition = []             :: [tuple()]
        %% 任务内容(初始进度)
        ,progress = []              :: [tuple()]
        %% 接受任务奖励
        ,accept_rewards = []        :: [tuple()]
        %% 提交任务奖励
        ,commit_rewards = []        :: [tuple()]
        %% 提交任务扣除
        ,commit_loss = []           :: [tuple()]
        %% 提交类型
        ,commit_type = 1            :: pos_integer()
        %% 该任务可完成多少次 对日常任务
        ,times = 1                  :: non_neg_integer()
        %% 描述
        ,desc = <<>>                :: list()
        %% 组别
        ,group = 0
        %% 层级
        ,layer = 0
        %% 关卡限制
        ,dungeon_id = 0
        %% 是否发放阶段任务奖励
        , is_auto_finished_gain = 0
        %% 是否自动领取
        ,auto_accept = 0            :: 0..1
        %% 周几才可接
        ,weekdays = []              :: [pos_integer()]
        %% 符合条件的服(空列表表示所有) [{P, ZoneId}] ZoneId为0表示当前平台所有服
        ,white_list = []        :: list()
        %% 踢除服(空列表表示不处理) [{P, ZoneId}] ZoneId为0表示当前平台所有服
        ,black_list = []        :: list()

        %%------- 其它用途 -------------------------
        %% 额外数据
        ,extra = []
        %% 是否获取前一任务的累计值
        ,val_from_prev = 0          :: 0 | 1
        %% 是否隐藏
        ,hide = 0                   :: 0 | 1
    }
).

%% 任务模块数据集合
-record(m_quest, {
        %% 版本
        ver = ?QUEST_VER
        %% 已接任务
        ,quest = []                 :: list()
        %% 可接任务
        ,acceptable = []            :: list()
        %% 已完成的任务(只能提交一次的任务，一般是主支线任务) [Id,...]
        ,finished = []              :: list()
        %% 每日完成的任务[quest_id....]
        , daily_finished = []
        %%------- 特殊任务数据结构 -------------------------
    }
).

%% 已接任务
-record(quest, {
        %% 任务编号
        id = 1                  :: pos_integer()
        %% 任务名称
        ,name = <<>>            :: binary()
        %% 任务类型
        ,type = ?quest_main     :: pos_integer()
        %% 是否已完成
        ,finish = 0             :: 0..2
        %% 任务品质
        ,quality = 0            :: 0..4
        %% 进度数据 #quest_progress{}
        ,progress = []          :: [tuple()]
        %% 接受任务时间
        ,accept_time = 0        :: non_neg_integer()
        %% 过期时间
        ,end_time = 0           :: non_neg_integer()
        %% 完成时间
        ,finish_time = 0        :: non_neg_integer()
        %% 循环任务进度
        ,round = 0              :: non_neg_integer()
    }
).

%% 任务进度
-record(quest_progress, {
        %% 进度编号
        id = 0          :: non_neg_integer()
        %% 进度类型(与监听事件类型相同)
        ,label          :: atom()
        %% 目标需求
        ,target = 0     :: non_neg_integer()
        %% 附加参数
        ,param = []     :: list()
        %% 是否已完成
        ,finish = 0     :: 0..1
        %% 该进度注册的相应触发器ID(在完成任务或放弃任务时需注销该触发器)
        ,trigger        :: undefined | tuple()
        %% 目标值
        ,target_val = 1 :: pos_integer()
        %% 当前值
        ,value = 0      :: non_neg_integer()
        %% 附加信息
        ,msg = <<>>     :: bitstring() | string()
        %% 额外数据{key, value}都是数值类型
        ,ext_data = []       :: [tuple()]
        %% 缓存动态额外数据{key :: term(), value :: term()}
        ,dyn_ext_data = []       :: [tuple()]
    }
).

%% 任务统计数据
-record(quest_stats, {
            %% 任务类型
            type = ?quest_main
            %% 数值型KV统计信息
            , stats = []
            %% 字符串型KV统计信息
            , desc = []
           }
       ).
