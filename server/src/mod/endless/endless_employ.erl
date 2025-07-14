%%----------------------------------------------------
%% 雇佣
%%
%% @author 
%%----------------------------------------------------
-module(endless_employ).
-export([
    appoint/2
    ,employ/4
    ,push_self_appoint/1
    ,push_self_employ/1
    ,list/1
    ,r_list/1
    ,sync/1
]).
-include("common.hrl").
-include("role.hrl").
-include("endless.hrl").
-include("partner.hrl").
-include("friend.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("combat.hrl").

%% @doc 获取英雄
-spec info(tuple()) -> {ok, #endless_employ{}} | {false, null} | {false, any()}.
info(Id) ->
    case ets:lookup(endless_employ, Id) of
        [Obj] -> {ok, Obj};
        [] -> {false, null};
        _Err -> {false, _Err}
    end.

%% @doc 个人英雄信息
-spec r_list(role_id()) -> list().
r_list(RoleId) ->
    ets:match_object(endless_employ, #endless_employ{id = {RoleId, '_'}, _ = '_'}).

%% @doc 推送派出伙伴信息
-spec push_self_appoint(#role{}) -> ok.
push_self_appoint(#role{id = RoleId}) ->
    L = r_list(RoleId),
    CliL = [{Id, Bid, PLev, Star, 0, Power, Ext} || #endless_employ{id = {_, Id}, bid = Bid, plev = PLev, star = Star, power = Power, ext = Ext} <- L],
    sys_conn:pack_send(23905, {CliL}),
    ok.

%% @doc 推送已雇佣伙伴
-spec push_self_employ(#role{}) -> ok.
push_self_employ(#role{m_endless = #m_endless{employ = L}}) ->
    CliL = [{Rid, SrvId, Name, Id, Bid, PLev, Star, 0, Power, Ext} || { {{Rid,SrvId}, Id}, Name, Bid, PLev, Star, _, _BreakLev, Power, Ext} <- L],
    sys_conn:pack_send(23906, {CliL}),
    ok.

%% @doc 指派英雄
-spec appoint(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
appoint(Role = #role{id = RoleId}, Id) ->
    OpenCond = endless_data:get_const(open_lev),
    case role_misc:check_open_cond(OpenCond, Role) of
        false ->
            {false, ?T("等级不足还不能派出英雄哟")};
        _ ->
            case info(RoleId) of
                {false, null} ->
                    do_appoint(Role, Id);
                {ok, #endless_employ{}} ->
                    {false, ?T("今天已选择过英雄了哦！请明天再来更换")};
                _ ->
                    {false, ?T("暂时无法派出英雄，请稍后再试")}
            end
    end.

do_appoint(Role = #role{id = RoleId, name = Name, m_endless = MEndless = #m_endless{appoint = Appoint}}, Id) ->
    Flag = cystal_resonate:can_employ(Role, Id),
    case partner_lib:get_partner(Role, Id) of
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄无法派遣")};
        #partner{} when Flag =:= false ->
            {false, ?T("该英雄在原力水晶槽位中已上阵")};
        #partner{power = Power, bid = Bid, star = Star, lev = PLev, break_lev = BreakLev, use_skin = UseSkin} ->
            GL = format:val_to_gain(endless_data:get_const(self_support_reward), appoint),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?LS("无尽试练指派"), util:fbin("派出英雄:~w", [Bid])),
                    Msg1 = format:gain_text(GL, NRole),
                    notice:alert(NRole, color:msg(?T("派遣成功，~ts"), [Msg1])),
                    D = #endless_employ{id = {RoleId, Id}, ext = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], rid = RoleId, rname = Name, power = Power, bid = Bid, plev = PLev, star = Star, quality = 0, break_lev = BreakLev, num = 0},
                    endless_mgr:update_data(D, employ),
                    Role1 = NRole#role{m_endless = MEndless#m_endless{appoint = [Id | Appoint]}},
                    Role2 = role_trigger:fire(#evt_endless_appoint{}, Role1),
                    push_self_appoint(Role2),
                    {ok, Role2};
                _ ->
                    {false, ?T("派遣失败")}
            end;
        _ ->
            {false, ?T("英雄不存在")}
    end.

%% @doc 雇佣英雄
-spec employ(#role{}, role_id(), pos_integer(), pos_integer()) -> {ok, #role{}, bitstring()} | {false, bitstring()}.
employ(#role{id = RoleId}, RoleId, _Id, _Flag) ->
    {false, ?T("不能雇佣自己的英雄")};
employ(Role = #role{m_endless = MEndLess = #m_endless{employ = L}}, TarRoleId, Id, ?endless_employ_cancle) ->
    case lists:keymember({TarRoleId, Id}, 1, L) of
        false ->
            {false, ?T("没有雇佣该英雄")};
        true ->
            NewL = lists:keydelete({TarRoleId, Id}, 1, L),
            NRole = Role#role{m_endless = MEndLess#m_endless{employ = NewL}},
            push_self_employ(NRole),
            {ok, NRole, ?T("取消成功")}
    end;
employ(Role = #role{m_endless = MEndLess = #m_endless{employ = L}}, TarRoleId = {0, <<>>}, Id, ?endless_employ_hire) ->
    case lists:keymember({TarRoleId, Id}, 1, L) of
        true ->
            {false, ?T("不能重复雇佣同一英雄")};
        false ->
            case endless_data:get_robot(Id) of
                #endless_robot_data{power = Power, rname = RName, bid = Bid, star = Star, lev = PLev} ->
                    NewL = [{{TarRoleId, Id}, RName, Bid, PLev, Star, 0, 0, Power, []} | L],
                    NRole = Role#role{m_endless = MEndLess#m_endless{employ = NewL}},
                    push_self_employ(NRole),
                    {ok, NRole, ?T("雇佣成功")};
                _ ->
                    {false, ?T("英雄不存在")}
            end
    end;
employ(Role = #role{m_endless = MEndLess = #m_endless{employ = L}, partner_bag = #partner_bag{partner_list = PList}}, TarRoleId, Id, ?endless_employ_hire) ->
    case lists:keymember({TarRoleId, Id}, 1, L) of
        true ->
            {false, ?T("不能重复雇佣同一英雄")};
        false ->
            MaxPower = case PList of
                           [_ | _] ->
                               #partner{power = PowerT} = list_util:keymax(PList, #partner.power),
                               PowerT;
                           _ -> 0
                       end,
            case info(TarRoleId) of
                {ok, #endless_employ{power = Power}} when Power > MaxPower * 1.2 ->
                    {false, ?T("英雄战力超出限制")};
                {ok, #endless_employ{id = {_, Id}, power = Power, ext = Ext, rname = RName, bid = Bid, star = Star, plev = PLev, break_lev = BreakLev}} ->
                    NewL = [{{TarRoleId, Id}, RName, Bid, PLev, Star, 0, BreakLev, Power, Ext} | L],
                    NRole = Role#role{m_endless = MEndLess#m_endless{employ = NewL}},
                    push_self_employ(NRole),
                    {ok, NRole, ?T("雇佣成功")};
                _ ->
                    {false, ?T("英雄不存在")}
            end
    end;
employ(_Role, _RoleId, _Id, _Flag) ->
    {false, ?T("雇佣失败")}.

%% @doc 获取可雇用英雄
-spec list(#role{}) -> list().
list(#role{lev = _Lev, m_friend = #m_friend{list = FList}, m_endless = #m_endless{employ = EmployL}}) ->
    Fun = fun(#friend_tmp{fid = Fid}, Acc) ->
        case ets:match_object(endless_employ, #endless_employ{rid = Fid, _ = '_'}, 1) of
            {L1, _} -> L1 ++ Acc;
            _ -> Acc
        end
    end,
    L = lists:foldl(Fun, [], FList),
    FriendL = [{Rid, SrvId, RName, Id, Bid, PLev, Star, 0, Power, holiday_return_new:is_return({Rid,SrvId}), Ext} || #endless_employ{id = {{Rid,SrvId}, Id}, rname = RName, bid = Bid, plev = PLev, star = Star, power = Power, ext = Ext} <- L],
    Fun2 = fun({EId = {{Rid2,SrvId2}, Id2}, RName2, Bid2, PLev2, Star2, _, _, Power2, Ext}, Acc2) ->  %% 处理数据不同步的显示
                    case lists:keymember(EId, #endless_employ.id, L)  of
                        true -> Acc2;
                        _ ->
                            [{Rid2, SrvId2, RName2, Id2, Bid2, PLev2, Star2, 0, Power2, holiday_return_new:is_return({Rid2,SrvId2}), Ext}|Acc2]
                    end;
              ({EId = {{Rid2,SrvId2}, Id2}, RName2, Bid2, PLev2, Star2, _, _, Power2}, Acc2) ->
                  case lists:keymember(EId, #endless_employ.id, L)  of
                      true -> Acc2;
                      _ ->
                          [{Rid2, SrvId2, RName2, Id2, Bid2, PLev2, Star2, 0, Power2, holiday_return_new:is_return({Rid2,SrvId2}), []}|Acc2]
                  end;
              (_, Acc2) -> Acc2
        end,
    EL = lists:foldl(Fun2, [], EmployL),
%%    RobotL = robot_list(Lev),
    FriendL ++ EL.

%%robot_list(Lev) ->
%%    case endless_data:robot_group(Lev) of
%%        GroupId when is_integer(GroupId)->
%%            List = endless_data:robot_list(GroupId),
%%            Fun = fun( #endless_robot_data{id = Id, rname = RName, bid = Bid, lev = PLev, star = Star, power = Power}, Acc) ->
%%                    [{0, <<>>, RName, Id, Bid, PLev, Star, 1, Power} | Acc]
%%                end,
%%            lists:foldl(Fun, [], List);
%%        _ ->
%%            []
%%    end.

%% @doc 同步更新派出伙伴信息
-spec sync(#role{}) -> ok.
sync(Role = #role{id = RoleId}) ->
    List = r_list(RoleId),
    do_sync(List, Role);
sync(_Role) -> ok.
do_sync([], _Role) ->
    ok;
do_sync([Employ = #endless_employ{id = {_, Id}} | T], Role = #role{name = RName}) ->
    case partner_lib:get_partner(Role, Id) of
        #partner{bid = Bid, lev = PLev, star = Star, power = Power, break_lev = BreakLev, use_skin = UseSkin} ->
            NewEmploy = Employ#endless_employ{rname = RName, ext = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], plev = PLev, star = Star, quality = 0, power = Power, break_lev = BreakLev, bid = Bid},
            endless_mgr:update_data(NewEmploy, employ);
        _ -> skip
    end,
    do_sync(T, Role).
