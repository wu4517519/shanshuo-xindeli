%%----------------------------------------------------
%% 伙伴助阵
%%
%% @author 
%%----------------------------------------------------
-module(partner_field).
-export([
    info/1
    ,save_field/2
    ,field_lev_up/1
    ,field_open/2
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("dungeon.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 助阵信息
info(Role) ->
    PartnerField = #partner_field{fields = Fields, lev = Lev} = get_partner_field(Role),
    LimitDungeon = partner_field_data:get_constant(open_level),
    MaxDunId = dungeon:max_dun_id(Role),
    if
        MaxDunId >= LimitDungeon, Fields == [] ->
            %% 判断开放
            NewFields = [{1, 0}],
            NewPartnerField = PartnerField#partner_field{fields = NewFields},
            {ok, 0, NewFields, set_partner_field(Role, NewPartnerField)};
        MaxDunId >= LimitDungeon ->
            {ok, Lev, Fields, Role};
        true ->
            case dungeon_data:get(LimitDungeon) of
                #dungeon_data{name = Name} ->
                    Msg = util:fbin(?T("助阵需通关~ts解锁"), [Name]),
                    {false, Msg};
                _ ->
                    {false, ?T("助阵未开放")}
            end
    end.

%% @doc 保存新的助阵阵容
save_field(Role = #role{partner_bag = #partner_bag{partner_field = PartnerField}}, Fields) ->
    case check_field(Role, Fields) of
        false -> {false, ?T("助阵阵容不合规")};
        _ ->
            NRole = set_partner_field(Role, PartnerField#partner_field{fields = Fields}),
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {ok, NRole2}
    end.
check_field(_Role, []) ->
    true;
check_field(Role, [{Pos, PartnerId}|OFields]) ->
    case check_right_field([pos, partner], Role, Pos, PartnerId) of
        true -> check_field(Role, OFields);
        _ -> false
    end;
check_field(_Role, _Arg) ->
    ?ERR("错误的参数:~w==", [_Arg]),
    false.

check_right_field([], _Role, _Pos, _PartnerId) -> true;
check_right_field([pos | Other], Role = #role{partner_bag = #partner_bag{partner_field = #partner_field{fields = Fields}}}, Pos, PartnerId) ->
    case lists:keyfind(Pos, 1, Fields) =/= false of
        true ->
            check_right_field(Other, Role, Pos, PartnerId);
        _ ->
            false
    end;
check_right_field([partner|_], Role, _Pos, PartnerId) ->
    case partner_lib:get_partner(Role, PartnerId) == false andalso PartnerId =/= 0 of
        true -> false;
        _ ->
            List = formation_lib:list_partners(Role),
            case lists:member(PartnerId, List) of
                false -> true;
                _ -> false
            end
    end;
check_right_field(_, _, _, _) ->
    false.

%% @doc 阵位解锁
-spec field_open(#role{}, pos_integer()) -> {ok, #role{}, pos_integer()} | {false, binary()}.
field_open(Role = #role{lev = Lev}, Pos) ->
    PartnerField = #partner_field{fields = Fields} = get_partner_field(Role),
    case lists:keyfind(Pos, 1, Fields) of
        false ->
            case partner_field_data:get_pos(Pos) of
                {_AttrAtom, _Ratio, _LimitLev, val_not_exist}  ->
                    {ok, Role};
                {_AttrAtom, _Ratio, LimitLev, Expend} when Lev >= LimitLev ->
                    Loss = format:val_to_loss(Expend, field_open),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            log:log_gain(Loss, Role, NRole, ?log_partner, util:fbin("助阵阵位解锁 Pos:~w", [Pos])),
                            NewPartnerField = PartnerField#partner_field{fields = [{Pos, 0}|Fields]},
                            {ok, set_partner_field(NRole, NewPartnerField)};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("未开放该阵位")}
            end;
        _ ->
            {false, ?T("该阵位已解锁")}
    end.

%% @doc 助阵升级
-spec field_lev_up(#role{}) -> {ok, #role{}} | {false, binary()}.
field_lev_up(Role) ->
    PartnerField = #partner_field{lev = Lev} = get_partner_field(Role),
    case partner_field_data:get_lev_expend(Lev) of
        L when is_list(L) ->
            Loss = format:val_to_loss(L, field_open),
            case role_gain:do(Role, Loss) of
                {ok, NRole} ->
                    log:log_gain(Loss, Role, NRole, ?log_partner, util:fbin("助阵升级 Lev:~w", [Lev])),
                    NewPartnerField = PartnerField#partner_field{lev = Lev+1},
                    NRole2 = set_partner_field(NRole, NewPartnerField),
                    NRole3 = partner_lib:ref_formation_attr(NRole2, 0),
                    {ok, Lev+1, set_partner_field(NRole3, NewPartnerField)};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("未开放下一等级")}
    end.

%% 获取助阵信息
get_partner_field(#role{partner_bag = #partner_bag{partner_field = PartnerField}}) ->
    PartnerField.

%% 设置助阵信息
set_partner_field(Role = #role{partner_bag = PBag}, PartnerField) ->
    Role#role{partner_bag = PBag#partner_bag{partner_field = PartnerField}}.