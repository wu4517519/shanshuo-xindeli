%%----------------------------------------------------
%%  位面改版
%%
%% @author linguohui
%%----------------------------------------------------
-module(planes_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("planes.hrl").
-include("var.hrl").
-include("planes_war_order.hrl").

%% 操作指定格子事件
handle(28600, {Line, Index, Action, Ext}, Role) ->
    case planes_evt:click(Role, Line, Index, Action, Ext) of
        {false, Reason} ->
            {reply, {?false, Reason, Line, Index, Action}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Line, Index, Action}, NRole};
        ok ->
            ok
    end;

%% 进入副本
handle(28601, {}, Role) ->
    case planes:enter_dun(Role) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("进入失败")}}
    end;

%% 获取基础数据信息
handle(28602, {}, Role) ->
    planes:push(Role, 28602),
    ok;

%% 获取格子数据信息
handle(28603, {}, Role) ->
    planes:push(Role, 28603),
    ok;

%% 进入下一层
handle(28604, {Floor, Difficulty}, Role) ->
    case planes:enter_floor(Role, Floor, Difficulty) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("进入失败")}}
    end;

%%获得该层通关奖励
handle(28605, {Floor}, Role) ->
    role:send_buff_begin(),
    case planes:get_floor_reward(Role, Floor) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("获得通关奖励失败")}}
    end;

%%计算变阵后总战力
handle(28610, {PushIds}, Role) ->
    planes:push(Role, 28610, PushIds),
    ok;

%%保存阵法
handle(28611, {FormationType, PosInfo, HallowsId}, Role = #role{m_planes = Planes}) ->
    case planes:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
        {ok, NewPosInfo} ->
            NewPlanes = Planes#m_planes{formation = {FormationType, NewPosInfo, HallowsId}},
            NewRole = Role#role{m_planes = NewPlanes},
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("保存阵法失败")}}
    end;

%%请求阵法
handle(28612, {}, Role) ->
    {FormationType, NewPosInfo, HId} = planes:get_formation(Role),
    {reply, {FormationType, NewPosInfo, HId}};

%%英雄背包
handle(28613, {}, Role) ->
    planes:push(Role, 28613),
    ok;

%% 请求位面战令基本信息
handle(28616, {}, Role) ->
    planes_war_order:push_base(Role),
    ok;

%% 领取等级礼包
handle(28617, {Lev}, Role) ->
    case planes_war_order:take_lev_reward(Role, Lev) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 是否弹出提示框
handle(28619, {}, Role = #role{m_planes_war_order = #m_planes_war_order{period_day = PeriodDay}}) ->
    IsPop = var:get_var(Role, day, ?var_day_planes_war_order_pop, ?true),
    NRole = var:set_var(Role, day, ?var_day_planes_war_order_pop, ?false),
    {reply, {IsPop, PeriodDay}, NRole};

%%查看buff详细信息
handle(28620, {}, Role) ->
    planes:push(Role, 28620),
    ok;

%%查看租借英雄详细信息
handle(28623, {Pos}, Role) ->
    planes:push(Role, 28623, Pos),
    ok;

%%本轮已获得奖励
handle(28625, {}, Role) ->
    planes:push(Role, 28625),
    ok;

handle(28626, {}, _Role) ->
%%    case role_misc:check_cd(planes_log, 2000) of
%%        true ->
%%            case lists:keyfind(Floor, #planes_floor.floor, FloorList) of
%%                #planes_floor{line = Line, difficulty = Difficulty} ->
%%                    log:save(custom, {Role, <<"位面玩家位置"/utf8>>,
%%                        [{msg, util:fbin(?LS("层数~w行数~w战力~w难度~w"), [Floor, Line, DunPower, Difficulty])}]});
%%                _ ->
%%                    ok
%%            end;
%%        _ ->
%%            ok
%%    end,
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
