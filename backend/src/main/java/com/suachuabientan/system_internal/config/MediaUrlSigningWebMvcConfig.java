package com.suachuabientan.system_internal.config;

import com.fasterxml.jackson.core.JsonGenerator;
import com.fasterxml.jackson.core.JsonParser;
import com.fasterxml.jackson.databind.DeserializationContext;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializerProvider;
import com.fasterxml.jackson.databind.deser.std.StdScalarDeserializer;
import com.fasterxml.jackson.databind.module.SimpleModule;
import com.fasterxml.jackson.databind.ser.std.StdScalarSerializer;
import com.suachuabientan.system_internal.common.util.MediaUrlSigner;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

import java.io.IOException;
import java.util.List;

/**
 * Registers a scoped Jackson module ONLY on Spring MVC's HTTP JSON converter copy
 * (leaving the shared ObjectMapper untouched for DB/Redis serialization):
 * - Outgoing JSON strings starting with {@code /api/v1/repair-media/} are signed with HMAC exp+sig.
 * - Incoming JSON strings starting with {@code /api/v1/repair-media/} have ephemeral exp+sig stripped
 *   so edits that echo back media URLs never persist transient signatures into PostgreSQL.
 */
@Configuration
public class MediaUrlSigningWebMvcConfig implements WebMvcConfigurer {

    private final ObjectProvider<MediaUrlSigner> mediaUrlSignerProvider;

    public MediaUrlSigningWebMvcConfig(ObjectProvider<MediaUrlSigner> mediaUrlSignerProvider) {
        this.mediaUrlSignerProvider = mediaUrlSignerProvider;
    }

    @Override
    public void extendMessageConverters(List<HttpMessageConverter<?>> converters) {
        MediaUrlSigner signer = mediaUrlSignerProvider.getIfAvailable();
        if (signer == null) {
            return;
        }

        SimpleModule signingModule = new SimpleModule("RepairMediaUrlSigningModule");
        signingModule.addSerializer(String.class, new StdScalarSerializer<String>(String.class) {
            @Override
            public void serialize(String value, JsonGenerator gen, SerializerProvider provider) throws IOException {
                if (value != null && value.startsWith(MediaUrlSigner.REPAIR_MEDIA_PREFIX)) {
                    gen.writeString(signer.signRepairMediaUrl(value));
                } else {
                    gen.writeString(value);
                }
            }
        });
        signingModule.addDeserializer(String.class, new StdScalarDeserializer<String>(String.class) {
            @Override
            public String deserialize(JsonParser p, DeserializationContext ctxt) throws IOException {
                String value = p.getValueAsString();
                if (value != null && value.startsWith(MediaUrlSigner.REPAIR_MEDIA_PREFIX)) {
                    return signer.stripSignatureParams(value);
                }
                return value;
            }
        });

        for (HttpMessageConverter<?> converter : converters) {
            if (converter instanceof MappingJackson2HttpMessageConverter jacksonConverter) {
                ObjectMapper httpCopy = jacksonConverter.getObjectMapper().copy();
                httpCopy.registerModule(signingModule);
                jacksonConverter.setObjectMapper(httpCopy);
            }
        }
    }
}
