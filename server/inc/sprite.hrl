%%----------------------------------------------------
%  精灵系统
%% @author lfl 240039421@qq.com
%%----------------------------------------------------

-define(m_sprite_hatch_ver, 5).                 %% 版本号
-define(sprite_hatch_ver, 2).                   %% 版本号
-define(m_sprite_tree_ver, 3).                  %% 版本号
-define(formation_sprite_ver, 1).               %% 精灵各玩法布阵版本号
-define(team_sprite_ver, 1).                    %% 精灵各玩法队伍布阵版本号
-define(plan_sprite_ver, 1).                    %% 精灵方案版本号

%% 常量
-define(sprite_open_lev, sprite_data:get_const(sprite_unlocked_lv)).  %% 精灵开启等级限制

-define(sprite_hatch_state_none, 0).            %% 孵化器状态:空闲
-define(sprite_hatch_state_do, 1).              %% 孵化器状态:进行中
-define(sprite_hatch_state_finish, 2).          %% 孵化器状态:完成


%% 角色精灵孵化信息
-record(m_sprite_hatch, {
    ver = ?m_sprite_hatch_ver
    ,list = []              %% 孵化器信息 [#sprite_hatch{}]
    ,day_privilege_mail = 0 %% 今日特权邮件是否发送
    ,day_buy_list = []      %% 每日购买精灵蛋/精灵道具信息

    %% 精灵图鉴
    ,handbook = []          %% 精灵图鉴
    %% 孵化保底信息
    ,baodi_info = []        %% 孵化保底信息 [{ItemBid, Num}|...]
}).

%% 孵化器信息
-record(sprite_hatch, {
    ver = ?sprite_hatch_ver
    ,id = 0                     %% 孵化器id
    ,is_open = 0                %% 孵化器等级
    ,lev = 0                    %% 孵化器等级
    ,do_id = 0                  %% 孵化中的宠物蛋id
    ,need_point = 0             %% 本次孵化总需孵化点
    ,do_point = 0               %% 已经孵化的孵化点
    ,state = 0                  %% 孵化状态
    ,end_time = 0               %% 孵化结束时间戳

    ,all_end_time = 0           %% 本次孵化结束时间戳
}).

%% 角色精灵孵化信息
-record(m_sprite_tree, {
    ver = ?m_sprite_tree_ver
    ,lev = 1                    %% 等级
    ,break_lev = 0              %% 突破等级
    ,all_attr                   %% 总属性
    ,sprites = []               %% 设置的精灵[{pos, bid}...]

    ,power = 0                  %% 战力
    ,max_power = 0              %% 历史最高战力


    %%各种玩法的精灵布阵#formation_sprite{}
    ,formation_list = []        ::list()
    %%精灵布阵方案#sprite_plan{}
    ,plan_list = []             ::list()
}).

 %%精灵各玩法布阵
-record(formation_sprite, {
    %%版本号
    ver = ?formation_sprite_ver ::pos_integer()
    %%阵法类型
    ,type = 0                   ::pos_integer()
    %%精灵布阵信息#team_sprite{}
    ,team_list = []             ::list()
}).

%% 精灵各玩法队伍布阵
-record(team_sprite, {
    %%版本号
    ver = ?team_sprite_ver      ::pos_integer()
    %%队伍序号
    ,team = 1                   ::pos_integer()
    %%使用的方案id 0表示没使用
    ,plan_id = 0                ::pos_integer()
    %%布阵信息{pos, bid}
    ,team_sprites = []          ::list()
}).

%% 精灵方案
-record(sprite_plan, {
    %%版本号
    ver = ?plan_sprite_ver      ::pos_integer()
    %%唯一id
    ,id = 1                     ::pos_integer()
    %%方案名字
    ,name = <<>>                ::string()
    %%布阵信息{pos, bid}
    ,plan_sprites = []          ::list()
}).