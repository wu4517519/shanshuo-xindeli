%%----------------------------------------------------
%% @hidden
%% @doc 协议映射相关函数
%% @author cayleung@gmail.com
%% @end
%----------------------------------------------------
-module(proto_lib).
-export([
      pack/2, unpack/2, unpack/3, convert_data/3
      ,repack/2, repack/4, pack_code_mate/1, unpack_code_mate/1
]
).
-include("common.hrl").
-include("protocol.hrl").

%% @spec pack(Cmd, Data) -> binary()
%% Cmd = int()
%% Data = tuple()
%% @doc 打包协议（功能模块不能调用
pack(Cmd, Data) ->
    case mapping:parser_mod(Cmd) of
        {ok, Proto} ->        %% 任何权限都可以打包
            case catch Proto:pack(Cmd, srv, Data) of
                {ok, Bin} ->
                    ?INFO("Cmd ~w PackSize:~w", [Cmd, byte_size(Bin)]),
                    Bin;
                {_, Reason} ->
                    ?ERR("打包数据出错[Cmd:~w][Data:~w][Reason:~w]", [Cmd, Data, Reason]),
                    <<>>
            end;
        _Err ->
            ?ERR("模块影射失败[~w]:~w ~w", [Cmd, Data, _Err]),
            <<>>
    end.

%% @doc 解包协议（功能模块不能调用
unpack(Cmd, Bin) ->
    unpack(Cmd, Bin, srv).

unpack(Cmd, Bin, CS) ->
    case mapping:parser_mod(Cmd) of
        {ok, Proto} ->
            case catch Proto:unpack(Cmd, CS, Bin) of
                {ok, Data} ->
                    {ok, Data};
                Any ->
                    ?ERR("解包数据出错[Cmd:~w][Reason:~w]", [Cmd, Any]),
                    {error, unknown}
            end;
        undefined -> {error, unknown}
    end.

%% @doc 重新打包协议 要求协议只在后面增加字段/整型字段类型调整
%% 带删除、整型变字符串等不支持
-spec repack(binary(), binary(), pos_integer(), binary()) -> binary().
repack(<<Code:16, Bin/binary>>, CodeMateList) ->
    case lists:keyfind(Code, 1, CodeMateList) of 
        {Code, Mate} ->
            {ok, ProtoMod} = mapping:parser_mod(Code),
            NewMate = ProtoMod:pack_mate(Code),
            NewBin = repack(Mate, NewMate, Code, Bin),
            <<Code:16, NewBin/binary>>;
        _ ->
            <<Code:16, Bin/binary>>
    end.
repack(Mate, Mate, _Code, Bin) -> Bin;
repack(OldMate, NewMate, Code, Bin) -> 
    <<OldLen:8, OldMate1/binary>> = OldMate,
    <<NewLen:8, NewMate1/binary>> = NewMate,
    {_, NewBin} = do_repack(OldLen, OldMate1, NewLen, NewMate1, 1, Code, Bin, <<>>),
    NewBin.
do_repack(0, _OldMate, 0, _NewMate, _Depth, _Code, OldBin, NewBin) ->
    {OldBin, NewBin};
do_repack(0, OldMate, NewLen, <<?proto_array:8, N:8, NewMate/binary>>, Depth, Code, OldBin, NewBin) -> %% 新加数组
    %%?INFO("add=========~w", [Depth]),
    NewMate1 = del_mate_(N, NewMate),
    do_repack(0, OldMate, NewLen - 1, NewMate1, Depth + 1, Code, OldBin, <<NewBin/binary, 0:16>>);
do_repack(0, OldMate, NewLen, <<Type:8, NewMate/binary>>, Depth, Code, OldBin, NewBin) -> %% 新加字段
    %%?INFO("add=========~w", [Depth]),
    do_repack(0, OldMate, NewLen - 1, NewMate, Depth + 1, Code, OldBin, <<NewBin/binary, (repack_(Type,repack_def_val(Type)))/binary>>);
do_repack(OldLen, <<?proto_array:8, N1:8, OldMate/binary>>, NewLen, <<?proto_array, N2:8, NewMate/binary>>, Depth, Code, OldBin, NewBin) -> %% 数组
    <<ArrLen:16, OldBin0/binary>> = OldBin,
    NewBin0 = <<NewBin/binary, ArrLen:16>>,
    {OldBin1, NewBin1} = do_repack_array(ArrLen, N1, OldMate, N2, NewMate, Depth * 100, Code, OldBin0, NewBin0),
    OldMate1 = del_mate_(N1, OldMate),
    NewMate1 = del_mate_(N2, NewMate),
    do_repack(OldLen - 1, OldMate1, NewLen - 1, NewMate1, Depth + 1, Code, OldBin1, NewBin1);
do_repack(OldLen, <<Type1:8, OldMate/binary>>, NewLen, <<Type2:8, NewMate/binary>>, Depth, Code, OldBin, NewBin) -> %% 常规字段
    %%?INFO("update=========~w type1:~w type2:~w", [Depth, Type1, Type2]),
    {V, OldBin1} = reunpack_(Type1, OldBin),
    NewBin1 = <<NewBin/binary, (repack_(Type2, V))/binary>>,
    do_repack(OldLen - 1, OldMate, NewLen - 1, NewMate, Depth + 1, Code, OldBin1, NewBin1).
do_repack_array(0, _N1, _OldMate, _N2, _NewMate, _Depth, _Code, OldBin, NewBin) ->
    {OldBin, NewBin};
do_repack_array(Len, N1, OldMate, N2, NewMate, Depth, Code, OldBin, NewBin) ->
    {OldBin1, NewBin1} = do_repack(N1, OldMate, N2, NewMate, Depth + 1, Code, OldBin, NewBin),
    do_repack_array(Len - 1, N1, OldMate, N2, NewMate, Depth, Code, OldBin1, NewBin1).


%% 删除丢弃指定数量协议描述信息
del_mate_(0, Mate) -> Mate;
del_mate_(N, <<?proto_array:8, N1:8, Mate/binary>>) -> 
    NewMate = del_mate_(N1, Mate),
    del_mate_(N - 1, NewMate);
del_mate_(N, <<_Type:8, Mate/binary>>) -> 
    del_mate_(N - 1, Mate).

repack_(?proto_int8, V) -> <<V:8/signed>>;
repack_(?proto_uint8, V) -> <<V:8>>;
repack_(?proto_int16, V) -> <<V:16/signed>>;
repack_(?proto_uint16, V) -> <<V:16>>;
repack_(?proto_int32, V) -> <<V:32/signed>>;
repack_(?proto_uint32, V) -> <<V:32>>;
repack_(?proto_int64, V) -> <<V:64/signed>>;
repack_(?proto_uint64, V) -> <<V:64>>;
repack_(?proto_float, V) -> <<V:64/float>>;
repack_(?proto_string, V) -> <<(byte_size(V)):16, V/binary>>;
repack_(?proto_byte, V) -> <<(byte_size(V)):32, V/binary>>.

reunpack_(?proto_int8, <<V:8/signed, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_uint8, <<V:8, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_int16, <<V:16/signed, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_uint16, <<V:16, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_int32, <<V:32/signed, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_uint32, <<V:32, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_int64, <<V:64/signed, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_uint64, <<V:64, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_float, <<V:64/float, Bin/binary>>)-> {V, Bin};
reunpack_(?proto_string, <<Len:16, Bin/binary>>)-> split_binary(Bin, Len);
reunpack_(?proto_byte, <<Len:32, Bin/binary>>)-> split_binary(Bin, Len).

repack_def_val(?proto_string) -> <<>>;
repack_def_val(?proto_byte) -> <<>>;
repack_def_val(_) -> 0.

%% @doc 打包协议描述信息
-spec pack_code_mate(list()) -> binary().
pack_code_mate(CodeList) ->
    do_pack_code_mate_(CodeList, <<(length(CodeList)):8>>).
do_pack_code_mate_([], Bin) ->
    Bin;
do_pack_code_mate_([Code | T], Bin) ->
    {ok, ProtoMod} = mapping:parser_mod(Code),
    Mate = ProtoMod:pack_mate(Code),
    do_pack_code_mate_(T, <<Bin/binary, Code:16, (byte_size(Mate)):16, Mate/binary>>).

%% @doc 解析协议描述信息
-spec unpack_code_mate(Bin::binary()) -> list().
unpack_code_mate(Bin) ->
    <<Num:8, Bin0/binary>> = Bin,
    do_unpack_code_mate_(Num, Bin0, []).
do_unpack_code_mate_(0, _Bin, L) ->
    L;
do_unpack_code_mate_(Num, <<Code:16, Len:16, Bin/binary>>, L) ->
    {Mate, Bin1} = split_binary(Bin, Len),
    do_unpack_code_mate_(Num - 1, Bin1, [{Code, Mate} | L]).

convert_data(D, Pos, _Type) when tuple_size(D) >= Pos -> element(Pos, D);
convert_data(_D, _Pos, str) -> <<>>;
convert_data(_D, _Pos, list) -> [];
convert_data(_D, _Pos, tuple) -> {};
convert_data(_D, _Pos, int) -> 0.
