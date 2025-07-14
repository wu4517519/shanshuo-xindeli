%%----------------------------------------------------
%% 远征雇佣
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(expedition_employ).
-export([
    push_self_appoint/1
    ,push_can_employ/1
    ,push_partner_info/1
    ,push_red_point/1
    ,appoint/2
    ,employ/3
    ,list/1
]).
-include("common.hrl").
-include("role.hrl").
-include("expedition.hrl").
-include("partner.hrl").
-include("friend.hrl").
-include("combat.hrl").

%% @doc 获取英雄
-spec info(tuple()) -> {ok, #expedition_employ{}} | {false, null} | {false, any()}.
info(Id) ->
    case ets:lookup(expedition_employ, Id) of
        [Obj] -> {ok, Obj};
        [] -> {false, null};
        _Err -> {false, _Err}
    end.

%% @doc 推送派出伙伴信息
-spec push_self_appoint(#role{}) -> ok.
push_self_appoint(#role{id = RoleId, m_expedition =  #m_expedition{appoint = Appoint}}) ->
    case Appoint =:= [] of
        true ->
            sys_conn:pack_send(24405, {[]});
        _ ->
            CliL = case info(RoleId) of
                       {ok, #expedition_employ{list = List}} ->
                           [{Id, Bid, PLev, Star, Power, Ext} || #expedition_employ_p{id = Id, ext = Ext, bid = Bid, lev = PLev, star = Star, power = Power}  <- List];
                       _ ->
                           []
                   end,
            sys_conn:pack_send(24405, {CliL})
    end,
    ok.

%% @doc 推送已雇佣伙伴
%%-spec push_self_employ(#role{}) -> ok.
%%push_self_employ(#role{m_expedition = #m_expedition{employ = L}}) ->
%%    CliL = [{Rid, SrvId, Name, Id, Bid, PLev, Star, Power} || { {{Rid,SrvId}, Id}, Name, Bid, PLev, Star, _BreakLev, Power, _} <- L],
%%    sys_conn:pack_send(24404, {CliL}),
%%    ok.

%% @doc 推送可雇佣伙伴
-spec push_can_employ(#role{}) -> ok.
push_can_employ(Role) ->
    CliL = expedition_employ:list(Role),
    sys_conn:pack_send(24406, {CliL}),
    ok.

%% @doc 推送上阵伙伴信息
-spec push_partner_info(#role{}) -> ok.
push_partner_info(#role{m_expedition = #m_expedition{employ = L, partner_hp = PartnerHp}}) ->
    CliL = [{Rid, SrvId, Name, Id, Bid, PLev, Star, Power, IsUsed, list_util:keyfind({{Rid,SrvId}, Id}, PartnerHp, 100), Ext} || { {{Rid,SrvId}, Id}, Name, Bid, PLev, Star, _BreakLev, Power, IsUsed, Ext} <- L],
    CliHP = [{PId, HpPer} || {PId, HpPer} <- PartnerHp, is_integer(PId)],
    sys_conn:pack_send(24409, {CliL, CliHP}),
    ok.

%% 红点
-spec push_red_point(#role{}) -> ok.
push_red_point(#role{m_expedition = #m_expedition{appoint = L}}) ->
    case L of
        [] -> sys_conn:pack_send(24411, {1});
        _ -> sys_conn:pack_send(24411, {0})
    end,
    ok.

%% @doc 指派英雄
-spec appoint(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
appoint(Role = #role{id = RoleId, name = Name, m_expedition = MExpedition = #m_expedition{appoint = Appoint}}, Id) ->
    case lists:member(Id, Appoint) of
        true ->
            {false, ?T("英雄已派出")};
        _ ->
            case partner_lib:get_partner(Role, Id) of
                #partner{end_time = EndTime} when EndTime =/= 0 ->
                    {false, ?T("赋能英雄无法派遣")};
                #partner{power = Power, bid = Bid, star = Star, lev = PLev, break_lev = BreakLev, use_skin = UseSkin} ->
                    case length(Appoint) < ?expedition_appoint_max of
                        true ->
                            P = #expedition_employ_p{ext = [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}], id = Id, power = Power, bid = Bid, lev = PLev, star = Star, break_lev = BreakLev, num = 0},
                            E = #expedition_employ{rid = RoleId, rname = Name, list = [P]},
                            expedition_mgr:update_data(E),
                            NRole = Role#role{m_expedition = MExpedition#m_expedition{appoint = [Id | Appoint]}},
                            push_self_appoint(NRole),
                            push_red_point(NRole),
                            {ok, NRole};
                        _ ->
                            {false, ?T("无法更换派遣英雄")}
                    end;
                _ ->
                    {false, ?T("英雄不存在")}
            end
    end.

%% @doc 雇佣英雄
-spec employ(#role{}, role_id(), pos_integer()) -> {ok, #role{}, bitstring()} | {false, bitstring()}.
employ(#role{id = RoleId}, RoleId, _Id) ->
    {false, ?T("不能雇佣自己的英雄")};
employ(Role = #role{m_expedition = MExpedition = #m_expedition{employ = L}}, TarRoleId, Id) ->
    case lists:keymember({TarRoleId, Id}, 1, L) of
        true ->
            {false, ?T("不能重复雇佣同一英雄")};
        false ->
            case length(L) < expedition_data:get_const(num_employees) of
                true ->
                    case info(TarRoleId) of
                        {ok, #expedition_employ{rname = RName, list = List}} ->
                            case lists:keyfind(Id, #expedition_employ_p.id, List) of
                                false ->
                                    {false, ?T("英雄不存在")};
                                #expedition_employ_p{power = Power, bid = Bid, star = Star, lev = PLev, break_lev = BreakLev, num = Num, ext = Ext} ->
                                    case Num < expedition_data:get_const(num_employment) of
                                        true ->
                                            expedition_mgr:info({employ, TarRoleId, Id}),
                                            IsUsed = ?false, %% 是否被使用过
                                            NewL = [{{TarRoleId, Id}, RName, Bid, PLev, Star, BreakLev, Power, IsUsed, Ext} | L],
                                            NRole = Role#role{m_expedition = MExpedition#m_expedition{employ = NewL}},
                                            push_can_employ(NRole),
                                            {ok, NRole, ?T("雇佣成功")};
                                        _ ->
                                            {false, ?T("该英雄已被别人雇佣啦")}
                                    end
                            end;
                        _ ->
                            {false, ?T("英雄不存在")}
                    end;
                _ ->
                    {false, ?T("今天雇佣次数已经达到上限")}
            end
    end.

%% @doc 获取可雇用英雄
-spec list(#role{}) -> list().
list(#role{m_friend = #m_friend{list = FList}, m_expedition = #m_expedition{employ = EmployL}, partner_bag = #partner_bag{partner_list = PList}}) ->
    MaxPower = case PList of
        [_ | _] ->
            #partner{power = PowerT} = list_util:keymax(PList, #partner.power),
            PowerT;
        _ -> 0
    end,
    Fun = fun(#friend_tmp{fid = Fid}, Acc) ->
        case info(Fid) of
            {ok, E = #expedition_employ{}} -> [E | Acc];
            _ -> Acc
        end
    end,
    L = lists:foldl(Fun, [], FList),
    FriendL = lists:flatten([[{Rid, SrvId, RName, Id, Bid, PLev, Star, Power, 0, Ext}  || #expedition_employ_p{ext = Ext, id = Id, bid = Bid, lev = PLev, star = Star, power = Power, num = Num}  <- List,
        (not lists:keymember({{Rid, SrvId}, Id}, 1, EmployL)) andalso Power =< (MaxPower * (expedition_data:get_const(war_ratio) / 1000)) andalso Num < expedition_data:get_const(num_employment)] || #expedition_employ{rid = {Rid,SrvId}, rname = RName, list = List} <- L]),
    HadEmployL = [{Rid, SrvId, Name, Id, Bid, PLev, Star, Power, 1, Ext2} || { {{Rid,SrvId}, Id}, Name, Bid, PLev, Star, _BreakLev, Power, _, Ext2} <- EmployL],
    FriendL ++ HadEmployL.
