%%----------------------------------------------------
%%  冒险RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(adventure_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("adventure.hrl").
-include("var.hrl").

%% 基本信息获取 
handle(20600, {}, Role) ->
    adventure:push_base(Role),
    ok;

%% BUFF信息获取 
handle(20601, {}, Role) ->
    adventure:push_buff(Role),
    ok;

%% 房间信息获取
handle(20602, {}, Role = #role{m_adventure = MAdventure = #m_adventure{id = Id}}) ->
    adventure:push_room(Role),
    NRole = Role#role{m_adventure = MAdventure#m_adventure{current_id = Id}},
    {ok, NRole};

%% 获取当前伙伴信息数据
handle(20604, {}, Role) ->
    adventure:push_partners(Role),
    ok;

%% 设置伙伴信息
handle(20605, {PIds}, Role) ->
    case adventure:set_partners(Role, PIds) of
        {ok, NRole, LasteNum} ->
            {reply, {?true, <<>>, LasteNum}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, 0}}
    end;

%% 背包内容
handle(20606, {}, Role) ->
    adventure:push_bag(Role),
    ok;

%% 技能使用
handle(20607, {SId, Val}, Role) ->
    case adventure:use_skill(Role, SId, Val) of 
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 进入指定房间号
handle(20608, {RoomId}, Role) ->
    role:send_buff_begin(),
    case adventure:enter_room(Role, RoomId) of 
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, RoomId}};
        {ok, NRole} ->
            role:send_buff_flush(),
            adventure:push_base(NRole),
            {reply, {?true, <<>>, RoomId}, NRole}
    end;

%% 技能信息获取 
handle(20609, {}, Role) ->
    adventure:push_skill(Role),
    ok;

%% 选择伙伴
handle(20610, {Id}, Role) ->
    case adventure:set_use_partner(Role, Id) of 
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, Id}}
    end;

%% 请求存活单位房间列表
handle(20611, {}, Role) ->
    adventure:push_unit_room(Role),
    ok;

%% 事件操作
handle(20620, {RoomId, Action, ExtList}, Role) ->
    erase(adventure_notice_msg),
    case adventure_action:do_evt(Role, #{room_id => RoomId, action => Action, ext => ExtList}) of 
        {false, Reason} ->
            {reply, {?false, Reason, RoomId, Action}};
        {false, Reason, 2} ->
            {reply, {2, Reason, RoomId, Action}};
        ok ->
            ok;
        {ok, NRole} ->
            drop_lib:drop_notice(erase(adventure_notice_msg)),
            {reply, {?true, <<>>, RoomId, Action}, NRole};
        {pass, NRole} ->
            drop_lib:drop_notice(erase(adventure_notice_msg)),
            {reply, {2, <<>>, RoomId, Action}, NRole}
    end;

%% 获取所有商品信息
handle(20632, {}, Role) ->
    adventure:push_shop(Role),
    ok;

%% 购买商品信息
handle(20633, {Id}, Role) ->
    case adventure:buy(Role, Id) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 每轮奖励展示
handle(20634, {}, Role) ->
    adventure:push_round_reward(Role),
    ok;

%% 领取每轮奖励
handle(20635, {Id}, Role) ->
    case adventure:get_round_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 购买驱魂药剂
handle(20636, {Num}, Role) when Num > 0 ->
    case adventure:buy_drug(Role, Num) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% %% 获取每层数据
%% handle(20640, {Floor, IsNotice}, Role) ->
%%     case adventure_mine:push_floor(Role, Floor, IsNotice) of
%%         {ok, NRole} ->
%%             {ok, NRole};
%%         _ ->
%%             ok
%%     end;
%% 
%% %% 获取具体矿脉信息
%% handle(20641, {Floor, RoomId}, Role) ->
%%     adventure_mine:push_room(Role, Floor, RoomId),
%%     ok;
%% 
%% %% 获取阵容数据
%% handle(20642, {}, #role{id = RoleId}) ->
%%     PIds = adventure_mine_lib:cluster_get_lock_partner_ids(RoleId),
%%     {reply, {PIds}};
%% 
%% %% 挑战矿脉
%% handle(20643, {Floor, RoomId, IsSkip}, Role) ->
%%     case adventure_mine:combat(Role, Floor, RoomId, IsSkip) of
%%         {ok, NRole} ->
%%             {reply, {?true, <<>>}, NRole};
%%         {false, Reason} ->
%%             {reply, {?false, Reason}}
%%     end;
%% 
%% %% 获取日志
%% handle(20644, {}, Role = #role{id = RoleId}) ->
%%     var:update_role_var_list(RoleId, other, [{del, ?var_role_var_adventure_mine_def}]),
%%     adventure_mine:push_log(Role),
%%     ok;
%% 
%% %% 布防守阵
%% handle(20646, {Floor, RoomId, FormationType, PosInfo, HallowsId}, Role) ->
%%     case adventure_mine:save_formation(Role, Floor, RoomId, FormationType, PosInfo, HallowsId) of
%%         ok ->
%%             {reply, {?true, ?T("布阵成功")}};
%%         {false, Reason} ->
%%             {reply, {?false, Reason}}
%%     end;
%% 
%% %% 获取今天已领取挑战奖励信息
%% handle(20647, {}, Role) ->
%%     adventure_mine:push_round_reward(Role),
%%     ok;
%% 
%% %% 领取每日挑战奖励
%% handle(20648, {Num}, Role) ->
%%     case adventure_mine:get_round_reward(Role, Num) of
%%         {ok, NRole} ->
%%             {reply, {?true, ?T("领取成功"), Num}, NRole};
%%         {false, Reason} ->
%%             {reply, {?false, Reason, Num}}
%%     end;
%% 
%% %% 放弃
%% handle(20651, {Floor, RoomId}, Role) ->
%%     case adventure_mine:give_up(Role, Floor, RoomId) of
%%         ok ->
%%             {reply, {?true, ?T("放弃成功")}};
%%         {false, Reason} ->
%%             {reply, {?false, Reason}}
%%     end;
%% 
%% %% 请求我的矿脉信息
%% handle(20652, {}, Role) ->
%%     adventure_mine:push_my_owned(Role),
%%     ok;
%% 
%% %% 有矿脉的层
%% handle(20653, {}, #role{id = RoleId}) ->
%%     Floor = adventure_mine_lib:cluster_get_owned_floor(RoleId),
%%     {reply, {Floor}};
%% 
%% %% 购买矿工
%% handle(20654, {Floor, RoomId, Type}, Role) ->
%%     role:send_buff_begin(),
%%     case adventure_mine:buy_miner(Role, Floor, RoomId, Type) of
%%         {ok, NRole} ->
%%             role:send_buff_flush(),
%%             {reply, {?true, ?T("购买成功"), Floor, RoomId, Type}, NRole};
%%         {false, Reason} ->
%%             role:send_buff_clean(),
%%             {reply, {?false, Reason, Floor, RoomId, Type}}
%%     end;
%% 
%% %% 购买次数
%% handle(20655, {}, Role) ->
%%     case adventure_mine:buy_count(Role) of
%%         {ok, NRole, MineCount, BuyCount} ->
%%             {reply, {?true, ?T("购买成功"),MineCount, BuyCount}, NRole};
%%         {false, Reason, MineCount, BuyCount} ->
%%             {reply, {?false, Reason, MineCount, BuyCount}}
%%     end;
%% 
%% %% 获取反击的数据
%% handle(20656, {TarId, TarSrvId}, Role) ->
%%     adventure_mine:push_back_atk(Role, {TarId, TarSrvId}),
%%     ok;
%% 
%% %% 请求日志红点
%% handle(20657, {}, #role{id = RoleId}) ->
%%     N = var:get_role_var(RoleId, other, ?var_role_var_adventure_mine_def, 0),
%%     Point = util:if_true(N > 0, ?true, ?false),                %% 是否有挑战记录
%%     {reply, {Point}};
%% 
%% %% 获取正在使用的圣器ID数据
%% handle(20658, {}, #role{id = RoleId}) ->
%%     List = adventure_mine_lib:cluster_get_used_hallows(RoleId),
%%     {reply, {List}};
%% 
%% %% 首次红点
%% handle(20659, {}, Role) ->
%%     IsFlag = var:get_var(Role, day, ?var_day_first_adventure_mine, ?true),
%%     {reply, {IsFlag}};
%% 
%% handle(20660, {Floor, RoomId}, #role{id = RoleId}) ->
%%     case role_misc:check_cd(rpc_20660, 5000) of
%%         true ->
%%             Pid = adventure_mine_lib:cluster_get_zone_pid(RoleId),
%%             adventure_mine_zone:info(Pid, {unlock_mine_manual, Floor, RoomId, RoleId}),
%%             {reply, {?true, <<>>}};
%%         _ ->
%%             {reply, {?false, <<>>}}
%%     end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
