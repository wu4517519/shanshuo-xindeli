%%----------------------------------------------------
%% 单位的动作相应处理
%%
%% @author wpf(wprehard@qq.com)
%% @end
%%----------------------------------------------------
-module(unit_action).
-export([
        action/3
        ,action/4
        ,do/4
    ]).

-include("common.hrl").
-include("gain.hrl").
-include("role.hrl").
-include("unit.hrl").
-include("pos.hrl").
-include("trigger.hrl").
-include("buff.hrl").
-include("var.hrl").
-include("condition.hrl").
-include("item.hrl").
-include("timer.hrl").
-include("combat.hrl").
-include("assets.hrl").

%% @doc 角色对指定单位的进行操作
-spec action(pos_integer(), pos_integer(), non_neg_integer(), #role{}) -> {ok, #role{}} | {error, bitstring()}.
action(BattleId, Id, Action, Role) ->
    action({BattleId, Id}, Action, Role).

%% @doc 角色操作地图单位
-spec action(UnitId :: tuple(), Action :: pos_integer(), #role{}) -> {ok} | {ok, bitstring()} | {ok, #role{}} | {ok, bitstring(), #role{}} | {false, bitstring()}.
action(UnitId, Action, Role = #role{pos = #pos{map_id = MapId, x = X, y = Y, srv_id = SrvId, map_bid = _MapBaseId}, pid = Pid}) ->
    case unit_mgr:info(SrvId, UnitId) of
        {ok, #unit{pid = Pid, type = Type}} when is_pid(Pid) andalso
        (
            Type =/= ?unit_mon
        ) ->
            {false, ?T("您不能操作该单位")};
        {ok, #unit{disabled = DisabledMsg}} when DisabledMsg =/= <<>> ->
            {false, DisabledMsg};
        {ok, #unit{pos = #pos{map_id = Map}}} when Map =/= MapId ->
            {false, ?T("您所在地图无法操作当前该单位")};
        {ok, #unit{type = ?unit_tele, pos = #pos{x = Tx, y = Ty}}}
        when abs(X - Tx) > 1000 orelse abs(Y - Ty) > 1000 ->
            ?ERR("unit_pos_distance====> {~w,~w}  {~w,~w}", [X, Y, Tx, Ty]),
            {false, ?T("再靠近一点点，我就让你走。")};
%%        {ok, #unit{pos = #pos{x = Tx, y = Ty}}} when abs(X - Tx) > 600 orelse abs(Y - Ty) > 600 ->
%%            {false, ?T("您距离该单位太远，无法操作")};
        {ok, Unit = #unit{base_id = BaseId}} ->
            #unit_data{condition = Cond} = unit_data:get(BaseId),
            case role_cond:check(Cond, Role) of
                {false, Msg} ->
                    {false, Msg};
                true ->
                    do(Unit, Action, null, Role)
            end;
        _ ->
            ?DEBUG("不存在的单位, 单位ID:~w, 地图ID:~w",[UnitId, _MapBaseId]),
            role:pack_send(proxy, Pid, 10262, UnitId), 
            {false, <<>>}
    end.

%% @doc 地图单位操作分类
-spec do(#unit{}, Action :: pos_integer(), Falg :: null | leader | member,  #role{}) -> {ok} | {ok, #role{}} | {ok, bitstring(), #role{}} | {false, bitstring()}.

do(Unit = #unit{minor_type = ?unit_minor_adventure}, _Action, _Flag, Role) ->
    adventure_action:click_unit(Role, Unit);
do(#unit{id = _Id, type = _Type, base_id = _BaseId, name = _UName}, _Action, _Flag, _Role) ->
    ?ERR("UnitName:~w Id:~w, Baseid:~w type:~w _Action:~w", [_UName, _Id, _BaseId, _Type, _Action]),
    {false, ?T("无效的单位操作")}.


