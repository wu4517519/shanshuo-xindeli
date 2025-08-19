%%----------------------------------------------------
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-record(xrefr_conf, { 
        extra_paths = []
        , xref_defaults  = []
        , dirs           = [sys_env:get(code_path) ++ "/ebin"]
    }).

-record(xrefr_warn, { 
        filename      
        , line      
        , source        
        , target        
        , check         
    }).
