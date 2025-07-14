%%----------------------------------------------------
%% 角色特殊外观处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(role_looks).
-export([
    init/0
    ,init/1
    ,login/1
    ,add/3
    ,del/2
    ,check/2
    ,find/2
    ,push/3
    ,calc/1
    ,activate/1
    ,activate/3
    ,del_activate/2
    ,push_info/1
    ,use/2
    ,look_used/1
    ,level_up/2
    ,do_open/2
    ,attr/1
]).
-include("common.hrl").
-include("role.hrl").
-include("looks.hrl").
-include("vip.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("gain.hrl").

%% @doc 角色数据初始化
-spec init() -> #m_look{}.
init() -> #m_look{use_id = 110401, list = []}.
%% 处理第一次改性别后 初始形象数据
init(Role = #role{platform = <<"verifyios">>, m_look = MLook = #m_look{list = List}}) ->
    RandId = util:rand_list(looks_data:list()),
    Role#role{m_look = MLook#m_look{use_id = RandId, list = [RandId | List]}};
init(Role = #role{sex = ?sex_female, m_look = MLook = #m_look{list = List}}) -> Role#role{m_look = MLook#m_look{use_id = 120402, list = [120402 | List]}};
init(Role = #role{m_look = MLook = #m_look{list = List}}) -> Role#role{m_look = MLook#m_look{use_id = 110401, list = [110401 | List]}}.

%% @doc 登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{m_look = D}) when not is_tuple(D) ->
    login(Role#role{m_look = init()});
login(Role) ->
    NRole = activate(Role),
    {ok, calc(NRole)}.


%% @doc 返回当前正在使用的形象
look_used(#role{m_look = #m_look{use_id = LookId}}) ->
    LookId.


%% @doc 增加外观
-spec add(#role{}, tuple(), add | check | replace) -> #role{}.
add(Role = #role{s_looks = Looks}, {Type, Mode, Val, Str}, add) ->
    Role#role{s_looks = [{Type, Mode, Val, Str} | Looks]};
add(Role = #role{s_looks = Looks}, {Type, Mode, Val, Str}, check) ->
    case lists:keyfind(Type, 1, Looks) of 
        false -> Role#role{s_looks = [{Type, Mode, Val, Str} | Looks]};
        _ -> Role 
    end;
add(Role = #role{s_looks = Looks}, {Type, Mode, Val, Str}, replace) ->
    Role#role{s_looks = lists:keystore(Type, 1, Looks, {Type, Mode, Val, Str})}.

%% @doc 删除外观
-spec del(#role{}, pos_integer() | [pos_integer()]) -> #role{}.
del(Role = #role{s_looks = Looks}, Types) when is_list(Types) ->
    NewLooks = [Look || Look <- Looks, not lists:member(element(1,Look), Types)],
    Role#role{s_looks = NewLooks};
del(Role = #role{s_looks = Looks}, Type) ->
    NewLooks = [Look || Look <- Looks, element(1,Look) =/= Type],
    Role#role{s_looks = NewLooks}.

%% @doc 判断角色指定外观是否存在
-spec check(#role{}, pos_integer() | [pos_integer()]) -> true | false.
check(Role, Type) ->
    find(Role, Type) =/= [].

%% @doc 找出指定外观信息
-spec find(#role{}, pos_integer() | [pos_integer()]) -> [tuple()].
find(#role{s_looks = Looks}, Types) when is_list(Types) ->
    [Look || Look <- Looks, lists:member(element(1,Look), Types)];
find(#role{s_looks = Looks}, Type) ->
    [Look || Look <- Looks, element(1,Look) =:= Type].

%% @doc 外观更新推送
-spec push(#role{}, #role{} | [tuple()], map_role | all | update) -> ok.
push(Role, #role{s_looks = OldLooks}, Label) ->
    push(Role, OldLooks, Label);
push(Role = #role{s_looks = NewLooks}, OldLooks, map_role) ->
    case length(NewLooks) =:= length(OldLooks) of 
        true ->
            case OldLooks -- NewLooks of 
                [] -> skip;
                _ -> map:role_update(Role) 
            end;
        _ -> map:role_update(Role) 
    end;
push(Role = #role{s_looks = NewLooks}, OldLooks, all) ->
    case length(NewLooks) =:= length(OldLooks) of 
        true ->
            case OldLooks -- NewLooks of 
                [] -> skip;
                _ -> map:role_looks(Role, NewLooks, 0) 
            end;
        _ -> map:role_looks(Role, NewLooks, 0) 
    end;
push(Role = #role{s_looks = NewLooks}, OldLooks, update) ->
    case calc_diff(NewLooks, OldLooks, []) of 
        [] -> skip;
        DiffLooks -> map:role_looks(Role, DiffLooks, 1) 
    end.
calc_diff([], OldLooks, DiffLooks) ->
    [{Type,Mode,0,<<>>} || {Type,Mode,_,_} <- OldLooks] ++ DiffLooks;
calc_diff([I = {Type,Mode,_,_} | Looks], OldLooks, DiffLooks) ->
    case [I1 || I1 = {Type1,Mode1,_,_} <- OldLooks, Type1 =:= Type, Mode1 =:= Mode] of 
        [] -> calc_diff(Looks, OldLooks, [I | DiffLooks]);
        [I] -> calc_diff(Looks, OldLooks -- [I], DiffLooks);
        L -> calc_diff(Looks, OldLooks -- L, [I | DiffLooks])
    end.

%% @doc 重新计算所有looks
-spec calc(#role{}) -> #role{}.
calc(Role = #role{m_look = #m_look{use_id = LookId}}) ->
    NewLooks = [{?looks_type_bid, 0, LookId, <<>>}],
    Role#role{s_looks = NewLooks}.

%% @doc 推送外观列表
-spec push_info(#role{}) -> ok.
push_info(#role{m_look = #m_look{use_id = LookId, list = L}}) ->
    NewList = lists:usort(L),   %%  过滤重复值
    sys_conn:pack_send(10345, {LookId, NewList}),
    ok.

%% @doc 激活形象
-spec do_open(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
do_open(Role = #role{m_look = Mlook = #m_look{list = L}}, Id) ->
    case check_can_open(Role, Id) of
        {false, Msg} ->
            {false, Msg};
        {ok, Expend} ->
            Loss = format:val_to_loss(Expend, role_look_open),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?role_looks_open, util:fbin(?T("形象激活：~w"), [Id])),
                    NewRole = NRole#role{m_look = Mlook#m_look{list = [Id|L]}},
                    push_info(NewRole),
                    NewRole2 = partner_lib:ref_partner_by_type(NewRole, [0], []),
                    {ok, NewRole2};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end
    end.
check_can_open(Role = #role{m_look = #m_look{list = L}}, Id) ->
    case lists:member(Id, L) of
        true -> {false, ?T("外观已激活")};
        _ ->
            case looks_data:get(Id) of
                Cache = #{expend := Expend = [_|_]} ->
                    case check_activate([lev, vip_lev, partner_skin, partner], Role, Cache) of
                        true ->
                            {ok, Expend};
                        {false, Msg} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("该形象无需主动激活")}
            end
    end.

%% @doc 获取形象加成属性
-spec attr(#role{}) -> list().
attr(#role{m_look = #m_look{list = L}}) ->
    lists:flatten([looks_data:get_attr(Id) || Id <- L]);
attr(_Role) -> [].

%% @doc 使用外观
-spec use(#role{}, Id::pos_integer()) -> {false, bitstring()} | {ok, #role{}}.
%%use(#role{m_look = #m_look{use_id = Id}}, Id) ->
%%    {false, ?T("没有变化")};
use(Role = #role{id = RoleId, m_look = MLook = #m_look{list = L}}, Id) ->
    case lists:member(Id, L) of 
        true ->
            NRole = calc(Role#role{m_look = MLook#m_look{use_id = Id, list = L}}),
            push(NRole, Role, update),
            guild_member:update(NRole, sync),
            arena_mgr:sync_role(NRole, all),
            sky_ladder_mgr:sync_role(NRole, all),
            role_robot:sync_role(NRole),
            rank_listener:update_val(look_id, RoleId, Id),
            {ok, NRole};
        _ ->
            case check_activate([lev, vip_lev, partner_skin, partner, expend], Role, looks_data:get(Id)) of
                true ->
                    NRole = calc(Role#role{m_look = MLook#m_look{use_id = Id, list = L}}),
                    push(NRole, Role, update),
                    guild_member:update(NRole, sync),
                    arena_mgr:sync_role(NRole, all),
                    sky_ladder_mgr:sync_role(NRole, all),
                    role_robot:sync_role(NRole),
                    rank_listener:update_val(look_id, RoleId, Id),
                    NRole2 = partner_lib:ref_partner_by_type(NRole, [0], []),
                    {ok, NRole2};
                {false, Reason} ->
                    {false, Reason}
            end
    end.

%% @doc 升级
-spec level_up(OldRole :: #role{}, Role :: #role{}) -> {ok, #role{}}.
level_up(_OldRole, Role) ->
    NRole = activate(Role),
    {ok, NRole}.

%% @doc 外观过期处理
-spec del_activate(#role{}, pos_integer()) -> #role{}.
del_activate(Role = #role{m_look = MLook = #m_look{use_id = UseId, list = L}}, LooksIds) ->
    NewUseId = util:if_true(lists:member(UseId, LooksIds), 110401, UseId),
    NRole = Role#role{m_look = MLook#m_look{use_id = NewUseId, list = L -- LooksIds}},
    push_info(NRole),
    NRole.

%% @doc 外观激活处理
-spec activate(#role{}) -> #role{}.
activate(Role = #role{m_look = MLook = #m_look{list = L}}) ->
    All = looks_data:list(),
    All0 = All -- L,
    AddL = [Id || Id <- All0, check_activate([lev, vip_lev, partner_skin, partner, expend], Role, looks_data:get(Id)) =:= true],
    NRole = Role#role{m_look = MLook#m_look{list = AddL ++ L}},
    NRole2 = partner_lib:ref_partner_by_type(NRole, [0], []),
    NRole2.

%% @doc 外观激活处理
-spec activate(#role{}, PartnerId :: integer(), Star::integer()) -> #role{}.
activate(Role = #role{m_look = MLook = #m_look{list = L}}, PartnerBid, Star) ->
    LooksIds = looks_data:get_looks_id({PartnerBid, Star}),
    Fun = fun(LooksId, Acc) ->
        case lists:member(LooksId, Acc) of
            false ->
                case check_activate([lev, vip_lev, partner_skin, partner, expend], Role, looks_data:get(LooksId)) of
                    true ->
                        [LooksId | Acc];
                    _ -> Acc
                end;
            _ ->
                Acc
        end
    end,
    NewLoosIds = lists:foldl(Fun, [], LooksIds),
    NewL = lists:usort(L ++ NewLoosIds),    %% 过滤重复值
    NRole = Role#role{m_look = MLook#m_look{list = NewL}},
    NewRole = change_use(NRole, lists:usort(NewLoosIds)),   %% 使用已激活的最高级皮肤
    NewRole.

change_use(Role, []) ->
    Role;
change_use(Role = #role{m_look = MLook = #m_look{use_id = UseId}}, [Id | Other]) ->
    PreId = looks_data:get_pre(Id),
    case UseId =:= PreId of
        true ->
            change_use(Role#role{m_look = MLook#m_look{use_id = Id}}, Other);
        _ ->
            change_use(Role, Other)
    end.

%% @doc 判断一个外观是否激活
-spec check_activate(list(), #role{}, #{}) -> true | {false, bitstring()}.
check_activate([lev | _], #role{lev = Lev}, #{lev := NeedLev}) when Lev < NeedLev ->
    {false, ?T("等级不足")};
check_activate([lev | Other], Role, Cache) ->
    check_activate(Other, Role, Cache);
check_activate([vip_lev | _], #role{m_vip = #m_vip{lev = Lev}}, #{vip_lev := NeedLev}) when Lev < NeedLev ->
    {false, ?T("VIP等级不足")};
check_activate([vip_lev | Other], Role, Cache) ->
    check_activate(Other, Role, Cache);
check_activate([partner | Other], Role = #role{partner_bag = #partner_bag{partner_list = List, partner_had = HadList}}, Cache = #{partner_id := Id, star := NeedStar}) ->
    case lists:keyfind(Id, 1, HadList) of
        {_, _Likes, _CommentNum, Star} when Star >= NeedStar -> check_activate(Other, Role, Cache);
        _ ->
            case lists:keyfind(Id, #partner.bid, List) of
                #partner{star = Star, end_time = 0} when Star >= NeedStar -> check_activate(Other, Role, Cache); %% 非限时的英雄才激活
                #partner{} -> {false, ?T("对应英雄星级不足")};
                false ->
                    {false, ?T("对应英雄未激活")}
            end
    end;
check_activate([partner_skin | Other], Role = #role{partner_bag = #partner_bag{partner_skins = Skins}}, Cache = #{skin_id := SkinId}) ->
    Now = date:unixtime(),
    case lists:keyfind(SkinId, #partner_skin.id, Skins) of
        #partner_skin{end_time = EndTime} when EndTime >= Now orelse EndTime == 0 -> check_activate(Other, Role, Cache);
        _ when SkinId == 0 ->
            check_activate(Other, Role, Cache);
        _  ->
            {false, ?T("对应英雄皮肤未激活")}
    end;
check_activate([expend | _], _Role, #{expend := [_|_]}) ->
    {false, ?T("消耗道具才能激活")};
check_activate([expend | Other], Role, Cache) ->
    check_activate(Other, Role, Cache);
check_activate([], _Role, _) -> true;
check_activate(_, _Role, _) ->
    {false, ?T("没有相应外观")}.

